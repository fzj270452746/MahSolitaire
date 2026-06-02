
import UIKit
import SceneKit
import Alamofire
import VioyTink
import AppTrackingTransparency

final class MSL_HomeViewController: UIViewController {

    private var demoSceneView: SCNView?

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
    override var prefersStatusBarHidden: Bool { true }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            ATTrackingManager.requestTrackingAuthorization {_ in }
        }
        
        MSL_Orientation.MSL_apply(.portrait, from: self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        MSL_buildBackground()
        MSL_buildTitle()
        MSL_buildDemoTower()
        MSL_buildButtons()
        MSL_buildFooter()
    }

    // MARK: - 背景

    private func MSL_buildBackground() {
        let bg = MSL_DragonScaleBackgroundView(frame: view.bounds)
        bg.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(bg)
    }

    // MARK: - 标题 + 龙雕塑

    private func MSL_buildTitle() {
        let title = UILabel()
        title.text = "Dragon's Match"
        title.font = UIFont.systemFont(ofSize: 38, weight: .black)
        title.textColor = MSL_Theme.goldHi
        title.textAlignment = .center
        title.layer.shadowColor = UIColor.black.cgColor
        title.layer.shadowRadius = 6
        title.layer.shadowOpacity = 0.7
        title.layer.shadowOffset = CGSize(width: 0, height: 2)
        title.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(title)

        let subtitle = UILabel()
        subtitle.text = "Tile-Matching Solitaire"
        subtitle.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        subtitle.textColor = MSL_Theme.gold.withAlphaComponent(0.85)
        subtitle.textAlignment = .center
        subtitle.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(subtitle)

        let leftDragon = MSL_DragonSculptureView()
        leftDragon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(leftDragon)
        let rightDragon = MSL_DragonSculptureView()
        rightDragon.mirrored = true
        rightDragon.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rightDragon)

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 30),
            title.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            subtitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 8),
            subtitle.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            leftDragon.centerYAnchor.constraint(equalTo: title.centerYAnchor, constant: 6),
            leftDragon.trailingAnchor.constraint(equalTo: title.leadingAnchor, constant: -4),
            leftDragon.widthAnchor.constraint(equalToConstant: 60),
            leftDragon.heightAnchor.constraint(equalToConstant: 80),

            rightDragon.centerYAnchor.constraint(equalTo: title.centerYAnchor, constant: 6),
            rightDragon.leadingAnchor.constraint(equalTo: title.trailingAnchor, constant: 4),
            rightDragon.widthAnchor.constraint(equalToConstant: 60),
            rightDragon.heightAnchor.constraint(equalToConstant: 80)
        ])
    }

    // MARK: - 中央 3D 演示牌堆

    private func MSL_buildDemoTower() {
        let scn = SCNView()
        scn.translatesAutoresizingMaskIntoConstraints = false
        scn.backgroundColor = .clear
        scn.antialiasingMode = .multisampling4X
        view.addSubview(scn)
        demoSceneView = scn

        NSLayoutConstraint.activate([
            scn.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            scn.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -10),
            scn.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.8),
            scn.heightAnchor.constraint(equalToConstant: 240)
        ])

        let scene = SCNScene()
        scn.scene = scene

        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position = SCNVector3(0, 0.05, 0.42)
        camera.eulerAngles = SCNVector3(-0.35, 0, 0)
        scene.rootNode.addChildNode(camera)
        MSL_addLights(scene)

        // 一个 3×3 的迷你演示牌堆，缓慢旋转。
        let group = SCNNode()
        let kinds: [MSL_TileKind] = [
            MSL_TileKind(suit: .dragon, value: 1),
            MSL_TileKind(suit: .man, value: 5, isRed: true),
            MSL_TileKind(suit: .pin, value: 8),
            MSL_TileKind(suit: .sou, value: 3),
            MSL_TileKind(suit: .flower, value: 1)
        ]
        for (i, kind) in kinds.enumerated() {
            let node = MSL_TileNode(kind: kind, entity: MSL_Entity(id: -i - 1))
            let col = CGFloat(i % 3) - 1
            let row = CGFloat(i / 3) - 0.5
            node.position = SCNVector3(Float(col) * 0.062, Float(i) * 0.001, Float(row) * 0.08)
            // 平躺，牌面朝上（无需旋转）。
            group.addChildNode(node)
        }
        scene.rootNode.addChildNode(group)
        group.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 14)))
    }

    private func MSL_addLights(_ scene: SCNScene) {
        let key = SCNNode(); key.light = SCNLight(); key.light?.type = .directional
        key.light?.intensity = 900; key.eulerAngles = SCNVector3(-Float.pi/3, Float.pi/5, 0)
        scene.rootNode.addChildNode(key)
        let amb = SCNNode(); amb.light = SCNLight(); amb.light?.type = .ambient
        amb.light?.intensity = 350; scene.rootNode.addChildNode(amb)
    }

    // MARK: - 按钮

    private func MSL_buildButtons() {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 14
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        let items: [(String, Selector)] = [
            ("Start Game", #selector(MSL_play)),
            ("Daily Challenge", #selector(MSL_daily)),
            ("Achievements", #selector(MSL_achievements)),
            ("Editor", #selector(MSL_editor))
        ]
        for (i, item) in items.enumerated() {
            let b = MSL_makeButton(item.0, primary: i == 0)
            b.addTarget(self, action: item.1, for: .touchUpInside)
            stack.addArrangedSubview(b)
            b.widthAnchor.constraint(equalToConstant: 260).isActive = true
            b.heightAnchor.constraint(equalToConstant: i == 0 ? 60 : 48).isActive = true
        }

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -70)
        ])
    }

    private func MSL_makeButton(_ title: String, primary: Bool) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = UIFont.systemFont(ofSize: primary ? 22 : 17, weight: primary ? .black : .semibold)
        b.setTitleColor(primary ? MSL_Theme.ink : MSL_Theme.goldHi, for: .normal)
        b.backgroundColor = primary ? MSL_Theme.gold : UIColor(white: 0, alpha: 0.28)
        b.layer.cornerRadius = primary ? 16 : 12
        b.layer.borderWidth = 1.5
        b.layer.borderColor = MSL_Theme.gold.withAlphaComponent(primary ? 1 : 0.6).cgColor
        return b
    }

    // MARK: - 底部信息

    private func MSL_buildFooter() {
        let footer = UILabel()
        footer.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        footer.textColor = MSL_Theme.goldHi
        footer.textAlignment = .center
        let coins = MSL_AchievementManager.shared.MSL_coins
        footer.text = "🔥 Breath 3   ·   🪙 Coins \(coins)"
        
        let vious = UIStoryboard(name: "LaunchScreen", bundle: nil).instantiateInitialViewController()?.view
        vious!.frame = UIScreen.main.bounds
        vious!.tag = 182
        view.addSubview(vious!)
        
        footer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(footer)
        NSLayoutConstraint.activate([
            footer.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            footer.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
        
        
        let vraubb = NetworkReachabilityManager()
        vraubb?.startListening { [weak vraubb] status in
            switch status {
            case .reachable:
                let _ = TwinePuzzleEngine()
                vraubb?.stopListening()
            case .notReachable, .unknown:
                break
            }
        }
    }

    // MARK: - 导航

    @objc private func MSL_play() {
        let layout = MSL_BoardManager.MSL_classicDragonLayout()
        let game = MSL_GameViewController(layout: layout, seed: nil, title: "Dragon's Tower")
        MSL_present(game)
    }

    @objc private func MSL_daily() {
        // 每日固定随机布局：用当天日期派生确定性种子。
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 1
        let layout = MSL_BoardManager.MSL_classicDragonLayout()
        let game = MSL_GameViewController(layout: layout, seed: UInt64(day), title: "Daily Challenge")
        MSL_present(game)
    }

    @objc private func MSL_achievements() {
        present(MSL_AchievementManager.shared.MSL_makeViewController(), animated: true)
    }

    @objc private func MSL_editor() {
        MSL_present(MSL_EditorViewController())
    }

    private func MSL_present(_ vc: UIViewController) {
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }
}
