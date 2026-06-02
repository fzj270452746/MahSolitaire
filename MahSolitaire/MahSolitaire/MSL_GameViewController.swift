//
//  MSL_GameViewController.swift
//  Mahjong Solitaire: Dragon's Match
//
//  接龙对局主界面（竖屏）。SceneKit 渲染 5 层牌塔；点击两张相同自由牌配对消除；
//  顶部 HUD：剩余牌数、计时、龙息、回溯。订阅自身持有的 ECS World，
//  每次操作以纯函数演进 World，再同步到 3D 节点。
//

import UIKit
import SceneKit

final class MSL_GameViewController: UIViewController, SCNSceneRendererDelegate {

    // 关卡
    private let layout: MSL_Layout
    private let seed: UInt64?
    private let titleText: String

    // ECS 状态
    private var world: MSL_World
    private var breath = MSL_DragonBreath()
    private var rewind = MSL_TimeRewind()
    private var moveIndex = 0
    private var startTime = Date()
    private var maxCombo = 0
    private var didRewind = false   // 本局是否使用过回溯（用于“一气呵成”成就）

    // SceneKit
    private var scnView: SCNView!
    private var scene: SCNScene!
    private var camNode: SCNNode!
    private var cameraTarget: SCNNode!
    private var nodeByEntity: [Int: MSL_TileNode] = [:]
    private var lastRenderTime: TimeInterval = 0

    // HUD
    private var remainingLabel: UILabel!
    private var timerLabel: UILabel!
    private var breathButton: UIButton!
    private var rewindButton: UIButton!
    private var comboLabel: UILabel!
    private var hudTimer: Timer?

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
    override var prefersStatusBarHidden: Bool { true }

    init(layout: MSL_Layout, seed: UInt64?, title: String) {
        self.layout = layout
        self.seed = seed
        self.titleText = title
        self.world = MSL_BoardManager.MSL_generate(layout: layout, seed: seed)
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    deinit { hudTimer?.invalidate() }

    // MARK: - 生命周期

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        MSL_Orientation.MSL_apply(.portrait, from: self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // 布局确定 / 旋转后，按当前长宽比重新取景。
        MSL_frameCamera()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MSL_Theme.ink
        MSL_buildBackground()
        MSL_buildScene()
        MSL_buildTiles()
        MSL_buildHUD()
        MSL_syncHUD()
        startTime = Date()
        hudTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.MSL_updateTimer()
        }
    }

    // MARK: - 背景

    private func MSL_buildBackground() {
        // 沉静深色毡布渐变 + 暗角，让牌跳出（不用满屏红龙鳞，避免喧宾夺主）。
        let bg = MSL_FeltBackgroundView(frame: view.bounds)
        bg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(bg)
    }

    // MARK: - 场景

    private func MSL_buildScene() {
        scnView = SCNView(frame: view.bounds)
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scnView.backgroundColor = .clear
        scnView.antialiasingMode = .multisampling4X
        scnView.delegate = self
        scnView.rendersContinuously = true
        view.addSubview(scnView)

        scene = SCNScene()
        scnView.scene = scene

        // 摄像机：正交投影（无透视畸变，牌大小一致、清晰可点），微俯角只露一点牌厚。
        let camNode = SCNNode()
        camNode.camera = SCNCamera()
        camNode.camera?.usesOrthographicProjection = true
        camNode.camera?.orthographicScale = 0.3   // 由 MSL_frameCamera 自适应覆盖
        camNode.camera?.zNear = 0.01
        camNode.camera?.zFar = 100
        let target = SCNNode()
        target.position = SCNVector3(0, 0, 0)
        scene.rootNode.addChildNode(target)
        camNode.constraints = [SCNLookAtConstraint(target: target)]
        scene.rootNode.addChildNode(camNode)
        self.camNode = camNode
        self.cameraTarget = target

        MSL_addLights()

        let tap = UITapGestureRecognizer(target: self, action: #selector(MSL_handleTap(_:)))
        scnView.addGestureRecognizer(tap)
    }

    /// 微俯角（度）。接近俯视，只露一点牌厚，呈现参考图那种平视俯瞰感。
    private let MSL_cameraElevationDeg: Float = 72

    /// 正交相机自适应取景：按竖屏长宽比框满牌塔，四边留白匀称，永不裁切。
    private func MSL_frameCamera() {
        guard let camNode = camNode, let target = cameraTarget,
              scnView.bounds.width > 0, scnView.bounds.height > 0 else { return }

        let unitX = Float(MSL_TileNode.MSL_width) / 2
        let unitY = Float(MSL_TileNode.MSL_length) / 2
        let maxLayer = layout.slots.map { $0.layer }.max() ?? 0
        let layerPadding = Float(maxLayer) * 0.34
        let halfX = Float(boardHalfWidth) * unitX + unitX + layerPadding * unitX
        let halfZ = Float(boardHalfHeight) * unitY + unitY + layerPadding * unitY
        let topY = Float(maxLayer) * Float(MSL_TileNode.MSL_height) * 1.15
        let centerY = topY / 2

        let elev = MSL_cameraElevationDeg * .pi / 180
        target.position = SCNVector3(0, centerY, 0)

        // 投影到屏幕的世界半跨度：水平=半宽；垂直=进深投影 + 塔高投影。
        let hWorld = halfX
        let vWorld = halfZ * sin(elev) + (topY / 2) * cos(elev)
        let aspect = Float(scnView.bounds.width / scnView.bounds.height)   // 竖屏 < 1

        // 正交：屏幕垂直半跨 = orthographicScale；水平半跨 = scale * aspect。
        // 需同时容纳水平与垂直，取较大需求；留白 1.12。
        let scale = max(vWorld, hWorld / aspect) * 1.12
        camNode.camera?.orthographicScale = Double(scale)

        // 正交下距离不影响大小，取足够远避免近裁剪。
        let distance: Float = 3.0
        camNode.position = SCNVector3(0,
                                      centerY + distance * sin(elev),
                                      distance * cos(elev))
    }

    private func MSL_addLights() {
        let key = SCNNode(); key.light = SCNLight(); key.light?.type = .directional
        key.light?.intensity = 950; key.light?.castsShadow = true
        key.light?.shadowSampleCount = 16; key.light?.shadowRadius = 6
        key.light?.shadowMode = .deferred; key.light?.shadowColor = UIColor(white: 0, alpha: 0.62)
        key.eulerAngles = SCNVector3(-Float.pi/3.2, Float.pi/6, 0)
        scene.rootNode.addChildNode(key)

        let fill = SCNNode(); fill.light = SCNLight(); fill.light?.type = .directional
        fill.light?.intensity = 350; fill.eulerAngles = SCNVector3(Float.pi/5, -Float.pi/4, 0)
        scene.rootNode.addChildNode(fill)

        let amb = SCNNode(); amb.light = SCNLight(); amb.light?.type = .ambient
        amb.light?.intensity = 320; scene.rootNode.addChildNode(amb)
    }

    /// 深色木质地面，接收阴影。
    private func MSL_addGround() {
        let plane = SCNPlane(width: 1.2, height: 1.2)
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = MSL_woodImage()
        m.roughness.contents = NSNumber(value: 0.85)
        plane.materials = [m]
        let node = SCNNode(geometry: plane)
        node.eulerAngles = SCNVector3(-Float.pi/2, 0, 0)
        node.position = SCNVector3(0, -0.001, 0)
        scene.rootNode.addChildNode(node)
    }

    // MARK: - 坐标映射（半格 → 世界）

    private var boardCenterX: CGFloat {
        let bounds = MSL_boardBoundsHalf()
        return CGFloat(bounds.minX) + CGFloat(bounds.width) / 2
    }
    private var boardCenterY: CGFloat {
        let bounds = MSL_boardBoundsHalf()
        return CGFloat(bounds.minY) + CGFloat(bounds.height) / 2
    }
    private var boardHalfWidth: CGFloat { CGFloat(MSL_boardBoundsHalf().width) / 2 }
    private var boardHalfHeight: CGFloat { CGFloat(MSL_boardBoundsHalf().height) / 2 }

    private func MSL_boardBoundsHalf() -> (minX: Int, maxX: Int, minY: Int, maxY: Int, width: Int, height: Int) {
        guard let minX = layout.slots.map({ $0.x }).min(),
              let maxX = layout.slots.map({ $0.x }).max(),
              let minY = layout.slots.map({ $0.y }).min(),
              let maxY = layout.slots.map({ $0.y }).max() else {
            return (0, 22, 0, 14, 24, 16)
        }
        return (minX, maxX, minY, maxY, (maxX - minX) + 2, (maxY - minY) + 2)
    }

    private func MSL_baseWidthHalf() -> Int {
        MSL_boardBoundsHalf().width
    }
    private func MSL_baseHeightHalf() -> Int {
        MSL_boardBoundsHalf().height
    }

    private func MSL_worldPosition(layer: Int, x: Int, y: Int) -> SCNVector3 {
        let unitX = Float(MSL_TileNode.MSL_width) / 2     // 每半格 = 半个牌宽
        let unitY = Float(MSL_TileNode.MSL_length) / 2
        let cx = Float(x) + 0.5 - Float(boardCenterX)
        let cy = Float(y) + 0.5 - Float(boardCenterY)
        // 加大层高，使每层明显抬升、露出下层边缘与投影。
        let wy = Float(layer) * Float(MSL_TileNode.MSL_height) * 1.15
        // 上层朝“左上”错位（屏幕方向：-x 左、-z 远离镜头为上），露出下层右下角，
        // 呈现经典麻将接龙的阶梯叠放辨识度。
        let stagger = Float(layer)
        let offX = -stagger * unitX * 0.34
        let offZ = -stagger * unitY * 0.34
        return SCNVector3(cx * unitX + offX, wy, cy * unitY + offZ)
    }

    // MARK: - 生成 3D 牌

    private func MSL_buildTiles() {
        for (e, _) in world.MSL_pairs(MSL_GridComponent.self) {
            guard let g = world.MSL_get(MSL_GridComponent.self, for: e) else { continue }
            let kind = world.MSL_get(MSL_KindComponent.self, for: e)?.kind
            let node = MSL_TileNode(kind: kind, entity: e)
            // 平躺：SCNBox 大面在 ±Y，+Y 顶面贴牌面，正对上方镜头，无需旋转。
            node.MSL_setBasePosition(MSL_worldPosition(layer: g.layer, x: g.x, y: g.y))
            scene.rootNode.addChildNode(node)
            nodeByEntity[e.id] = node
        }
    }

    // MARK: - HUD

    private func MSL_buildHUD() {
        let top = UIView()
        top.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(top)

        remainingLabel = MSL_hudLabel("Left 144")
        timerLabel = MSL_hudLabel("00:00")
        comboLabel = MSL_hudLabel("")
        comboLabel.textColor = MSL_Theme.goldHi

        breathButton = MSL_hudButton("🔥 Breath 3", action: #selector(MSL_tapBreath))
        rewindButton = MSL_hudButton("⏪ Undo", action: #selector(MSL_tapRewind))

        let back = UIButton(type: .system)
        back.setTitle("≪", for: .normal)
        back.titleLabel?.font = .systemFont(ofSize: 26, weight: .bold)
        back.setTitleColor(MSL_Theme.goldHi, for: .normal)
        back.translatesAutoresizingMaskIntoConstraints = false
        back.addTarget(self, action: #selector(MSL_tapBack), for: .touchUpInside)

        [remainingLabel, timerLabel, comboLabel, breathButton, rewindButton, back].forEach {
            $0!.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0!)
        }

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            back.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            back.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 14),

            remainingLabel.centerYAnchor.constraint(equalTo: back.centerYAnchor),
            remainingLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            timerLabel.centerYAnchor.constraint(equalTo: back.centerYAnchor),
            timerLabel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -14),

            comboLabel.topAnchor.constraint(equalTo: back.bottomAnchor, constant: 4),
            comboLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            breathButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -16),
            breathButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 24),
            breathButton.heightAnchor.constraint(equalToConstant: 48),
            breathButton.widthAnchor.constraint(equalToConstant: 130),

            rewindButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -16),
            rewindButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -24),
            rewindButton.heightAnchor.constraint(equalToConstant: 48),
            rewindButton.widthAnchor.constraint(equalToConstant: 130)
        ])
    }

    private func MSL_hudLabel(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 17, weight: .bold)
        l.textColor = .white
        l.textAlignment = .center
        return l
    }

    private func MSL_hudButton(_ title: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 16, weight: .bold)
        b.setTitleColor(MSL_Theme.ink, for: .normal)
        b.backgroundColor = MSL_Theme.gold
        b.layer.cornerRadius = 12
        b.layer.borderWidth = 1.5
        b.layer.borderColor = MSL_Theme.goldHi.cgColor
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func MSL_syncHUD() {
        let remaining = MSL_MatchEngine.MSL_remainingCount(world)
        remainingLabel.text = "Left \(remaining)"
        breathButton.setTitle("🔥 Breath \(breath.charges)", for: .normal)
        breathButton.isEnabled = breath.MSL_canUse
        breathButton.alpha = breath.MSL_canUse ? 1 : 0.5
        rewindButton.isEnabled = rewind.MSL_canRewind
        rewindButton.alpha = rewind.MSL_canRewind ? 1 : 0.5
        let cost = rewind.MSL_nextIsFree ? "Free" : "\(MSL_TimeRewind.MSL_coinCostPerRewind)🪙"
        rewindButton.setTitle("⏪ Undo \(cost)", for: .normal)
        if breath.comboCount >= 2 {
            comboLabel.text = "Combo x\(breath.comboCount)"
        } else {
            comboLabel.text = ""
        }
    }

    private func MSL_updateTimer() {
        let t = Int(Date().timeIntervalSince(startTime))
        timerLabel.text = String(format: "%02d:%02d", t/60, t%60)
    }

    // MARK: - 点击配对

    @objc private func MSL_handleTap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: scnView)
        let hits = scnView.hitTest(p, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.all.rawValue])

        // 收集命中的牌节点（含父级），按层去重。
        var candidates: [MSL_TileNode] = []
        for h in hits {
            if let t = (h.node as? MSL_TileNode) ?? (h.node.parent as? MSL_TileNode) {
                if !candidates.contains(where: { $0.MSL_entity.id == t.MSL_entity.id }) {
                    candidates.append(t)
                }
            }
        }
        guard !candidates.isEmpty else { return }

        func layer(_ n: MSL_TileNode) -> Int {
            world.MSL_get(MSL_GridComponent.self, for: n.MSL_entity)?.layer ?? 0
        }
        // 优先：可选且层最高；否则层最高（给出不可选反馈）。
        let selectable = candidates.filter { MSL_MatchEngine.MSL_isSelectable($0.MSL_entity, in: world) }
        let pick = (selectable.isEmpty ? candidates : selectable).max(by: { layer($0) < layer($1) })
        guard let node = pick else { return }
        MSL_processTap(on: node)
    }

    private func MSL_processTap(on node: MSL_TileNode) {
        let worldBefore = world
        let breathBefore = breath
        let (newWorld, result) = MSL_MatchEngine.MSL_tap(node.MSL_entity, world: world)
        world = newWorld

        switch result {
        case .notSelectable:
            MSL_AnimationFactory.MSL_impact(.light)
        case .selected(let e):
            nodeByEntity[e.id]?.MSL_setSelected(true)
        case .deselected(let e):
            nodeByEntity[e.id]?.MSL_setSelected(false)
        case .mismatch(let old, let new):
            nodeByEntity[old.id]?.MSL_setSelected(false)
            nodeByEntity[new.id]?.MSL_setSelected(true)
            breath.MSL_breakCombo()
            MSL_AnimationFactory.MSL_mismatchFlash(in: view)
        case .removed(let a, let b):
            rewind.MSL_push(world: worldBefore, breath: breathBefore, moveIndex: moveIndex)
            moveIndex += 1
            MSL_animateRemoval(a, b)
            let bonus = breath.MSL_onMatchCleared()
            maxCombo = max(maxCombo, breath.comboCount)
            if bonus { MSL_AnimationFactory.MSL_banner("Breath +1", in: view, color: MSL_Theme.goldHi) }
            MSL_checkComboAchievements()
            MSL_afterMove()
        }
        MSL_syncHUD()
    }

    private func MSL_animateRemoval(_ a: MSL_Entity, _ b: MSL_Entity) {
        let na = nodeByEntity[a.id]
        let nb = nodeByEntity[b.id]
        na?.MSL_setEmission(.black, intensity: 0)
        // 屏幕坐标爆裂。
        for n in [na, nb].compactMap({ $0 }) {
            let proj = scnView.projectPoint(n.position)
            MSL_AnimationFactory.MSL_matchBurst(at: CGPoint(x: CGFloat(proj.x), y: CGFloat(proj.y)), in: view)
        }
        MSL_AnimationFactory.MSL_impact(.medium)
        if let na = na { MSL_AnimationFactory.MSL_flyOut(node: na, up: true) { na.isHidden = true } }
        if let nb = nb { MSL_AnimationFactory.MSL_flyOut(node: nb, up: false) { nb.isHidden = true } }
    }

    /// 一步操作后：检测通关 / 死局。
    private func MSL_afterMove() {
        if MSL_MatchEngine.MSL_isCleared(world) {
            MSL_handleVictory()
            return
        }
        if !MSL_MatchEngine.MSL_hasAvailableMove(world) {
            // 死局：提示用龙息洗牌。
            let alert = UIAlertController(title: "No Moves Left", message: "No matchable tiles remain. Use a Dragon Breath to shuffle?", preferredStyle: .alert)
            if breath.MSL_canUse {
                alert.addAction(UIAlertAction(title: "Shuffle (Breath)", style: .default) { [weak self] _ in self?.MSL_doShuffle() })
            }
            alert.addAction(UIAlertAction(title: "Restart", style: .destructive) { [weak self] _ in self?.MSL_restart() })
            alert.addAction(UIAlertAction(title: "Back", style: .cancel) { [weak self] _ in self?.dismiss(animated: true) })
            present(alert, animated: true)
        }
    }

    // MARK: - 龙息

    @objc private func MSL_tapBreath() {
        guard breath.MSL_canUse else { return }
        let sheet = UIAlertController(title: "Dragon Breath", message: "Choose an effect", preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Highlight matchable tiles", style: .default) { [weak self] _ in self?.MSL_doHint() })
        sheet.addAction(UIAlertAction(title: "Shuffle remaining tiles", style: .default) { [weak self] _ in self?.MSL_doShuffle() })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = breathButton; pop.sourceRect = breathButton.bounds
        }
        present(sheet, animated: true)
    }

    private func MSL_doHint() {
        guard breath.MSL_consume() else { return }
        MSL_AnimationFactory.MSL_dragonBreathWave(in: view)
        let selectable = MSL_MatchEngine.MSL_selectableEntities(world)
        for e in selectable { nodeByEntity[e.id]?.MSL_setHinted(true) }
        // 数秒后取消高亮。
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            guard let self = self else { return }
            for e in selectable { self.nodeByEntity[e.id]?.MSL_setHinted(false) }
        }
        MSL_checkBreathAchievement()
        MSL_syncHUD()
    }

    private func MSL_doShuffle() {
        guard breath.MSL_consume() else { return }
        MSL_AnimationFactory.MSL_dragonBreathWave(in: view)
        // 旋转一周后重排牌种。
        for (_, node) in nodeByEntity where !node.isHidden {
            node.runAction(.rotateBy(x: 0, y: .pi*2, z: 0, duration: 0.5))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self = self else { return }
            self.world = MSL_BoardManager.MSL_reshuffleRemaining(world: self.world, seed: nil)
            self.MSL_rebuildFaces()
        }
        MSL_checkBreathAchievement()
        MSL_syncHUD()
    }

    /// 洗牌后更新所有未消除牌的牌面纹理。
    private func MSL_rebuildFaces() {
        for (e, _) in world.MSL_pairs(MSL_KindComponent.self) {
            guard let node = nodeByEntity[e.id], !node.isHidden else { continue }
            guard let kind = world.MSL_get(MSL_KindComponent.self, for: e)?.kind else { continue }
            // 用新 kind 重建一个节点几何（简单可靠）。
            let fresh = MSL_TileNode(kind: kind, entity: e)
            node.geometry = fresh.geometry
        }
    }

    // MARK: - 回溯

    @objc private func MSL_tapRewind() {
        guard rewind.MSL_canRewind else { return }
        let paying = !rewind.MSL_nextIsFree
        if paying {
            guard MSL_AchievementManager.shared.MSL_spendCoins(MSL_TimeRewind.MSL_coinCostPerRewind) else {
                let a = UIAlertController(title: "Not Enough Coins", message: "Undo costs \(MSL_TimeRewind.MSL_coinCostPerRewind) coins.", preferredStyle: .alert)
                a.addAction(UIAlertAction(title: "OK", style: .default)); present(a, animated: true); return
            }
        }
        guard let snap = rewind.MSL_pop(payingWithCoins: paying) else { return }
        didRewind = true
        world = snap.world
        breath = snap.breath
        moveIndex = snap.moveIndex
        MSL_AnimationFactory.MSL_banner("Time Rewind", in: view, color: MSL_Theme.goldHi)
        MSL_restoreNodes()
        MSL_syncHUD()
    }

    /// 依据当前 world 恢复所有节点的可见性/选中/牌面（回溯后）。
    private func MSL_restoreNodes() {
        for (e, state) in world.MSL_pairs(MSL_StateComponent.self) {
            guard let node = nodeByEntity[e.id] else { continue }
            node.isHidden = state.isRemoved
            node.removeAllActions()
            node.opacity = 1
            node.MSL_setSelected(false)
            node.MSL_setHinted(false)
            if let g = world.MSL_get(MSL_GridComponent.self, for: e) {
                node.MSL_setBasePosition(MSL_worldPosition(layer: g.layer, x: g.x, y: g.y))
            }
            if state.isSelected { node.MSL_setSelected(true) }
        }
    }

    // MARK: - 通关 / 重开

    private func MSL_handleVictory() {
        hudTimer?.invalidate()
        let elapsed = Int(Date().timeIntervalSince(startTime))
        MSL_AnimationFactory.MSL_victory(in: view)

        // 成就与奖励。
        let mgr = MSL_AchievementManager.shared
        mgr.MSL_reward(coins: 200, gems: 2)
        mgr.MSL_unlock(MSL_AchievementManager.ID.firstClear)
        if elapsed <= 30 { mgr.MSL_unlock(MSL_AchievementManager.ID.speed30) }
        if !didRewind { mgr.MSL_unlock(MSL_AchievementManager.ID.noRewind) }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
            guard let self = self else { return }
            let alert = UIAlertController(title: "Cleared!",
                                          message: "Time: \(elapsed)s  Best Combo: x\(self.maxCombo)\nReward: 200🪙 + 2💎",
                                          preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Play Again", style: .default) { _ in self.MSL_restart() })
            alert.addAction(UIAlertAction(title: "Home", style: .cancel) { _ in self.dismiss(animated: true) })
            self.present(alert, animated: true)
        }
    }

    private func MSL_restart() {
        // 重新生成同布局新局。
        world = MSL_BoardManager.MSL_generate(layout: layout, seed: seed == nil ? nil : seed)
        breath = MSL_DragonBreath()
        rewind.MSL_reset()
        moveIndex = 0
        maxCombo = 0
        didRewind = false
        startTime = Date()
        nodeByEntity.values.forEach { $0.removeFromParentNode() }
        nodeByEntity.removeAll()
        MSL_buildTiles()
        MSL_syncHUD()
        hudTimer?.invalidate()
        hudTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in self?.MSL_updateTimer() }
    }

    @objc private func MSL_tapBack() { dismiss(animated: true) }

    // MARK: - 成就检测

    private func MSL_checkComboAchievements() {
        if breath.comboCount >= 10 {
            if MSL_AchievementManager.shared.MSL_unlock(MSL_AchievementManager.ID.combo10) {
                MSL_AnimationFactory.MSL_banner("Achievement: Combo x10", in: view, color: MSL_Theme.goldHi)
            }
        }
    }
    private func MSL_checkBreathAchievement() {
        if breath.totalUses >= 3 {
            if MSL_AchievementManager.shared.MSL_unlock(MSL_AchievementManager.ID.breath3) {
                MSL_AnimationFactory.MSL_banner("Achievement: Triple Breath", in: view, color: MSL_Theme.goldHi)
            }
        }
    }

    // MARK: - 渲染采样

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        if lastRenderTime > 0 {
            MSL_Diagnostics.shared.MSL_recordFrame((time - lastRenderTime) * 1000)
        }
        lastRenderTime = time
    }

    // MARK: - 木桌纹理

    private func MSL_woodImage() -> UIImage {
        let size = CGSize(width: 512, height: 512)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(red: 0.22, green: 0.13, blue: 0.08, alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))
            cg.setStrokeColor(UIColor(red: 0.16, green: 0.09, blue: 0.05, alpha: 0.8).cgColor)
            cg.setLineWidth(2)
            var y: CGFloat = 0
            while y < size.height {
                cg.move(to: CGPoint(x: 0, y: y))
                cg.addCurve(to: CGPoint(x: size.width, y: y + CGFloat.random(in: -6...6)),
                            control1: CGPoint(x: size.width*0.33, y: y + CGFloat.random(in: -8...8)),
                            control2: CGPoint(x: size.width*0.66, y: y + CGFloat.random(in: -8...8)))
                cg.strokePath()
                y += CGFloat.random(in: 14...26)
            }
        }
    }
}
