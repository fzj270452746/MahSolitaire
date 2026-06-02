//
//  MSL_TileNode.swift
//  Mahjong Solitaire: Dragon's Match
//
//  单张麻将牌的 SceneKit 节点（SCNNode 子类）。圆角长方体 + PBR 材质 + 程序化纹理 +
//  投影。作为 ECS 的“渲染组件”，持有对应实体 ID，便于点击命中后回查 World。
//

import SceneKit
import UIKit

final class MSL_TileNode: SCNNode {

    // 规格尺寸。
    static let MSL_width: CGFloat = 0.05
    static let MSL_height: CGFloat = 0.035
    static let MSL_length: CGFloat = 0.07
    static let MSL_chamfer: CGFloat = 0.005

    let MSL_entity: MSL_Entity
    private(set) var MSL_kind: MSL_TileKind?
    private var basePosition = SCNVector3Zero
    private var isLifted = false

    init(kind: MSL_TileKind?, entity: MSL_Entity) {
        self.MSL_entity = entity
        self.MSL_kind = kind
        super.init()
        MSL_build()
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - 几何

    private func MSL_build() {
        let box = SCNBox(width: MSL_TileNode.MSL_width,
                         height: MSL_TileNode.MSL_height,
                         length: MSL_TileNode.MSL_length,
                         chamferRadius: MSL_TileNode.MSL_chamfer)
        let face = MSL_faceMaterial()
        let side = MSL_sideMaterial()
        let back = MSL_backMaterial()
        // SCNBox 面序：前(+Z) 右(+X) 后(-Z) 左(-X) 上(+Y) 下(-Y)。
        // 牌平躺：牌面贴上面(+Y)。
        box.materials = [side, side, side, side, face, back]
        geometry = box
        castsShadow = true
    }

    private func MSL_faceMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        if let kind = MSL_kind {
            m.diffuse.contents = MSL_TextureGenerator.shared.MSL_face(for: kind)
        } else {
            m.diffuse.contents = MSL_Theme.parchment
        }
        m.metalness.contents = NSNumber(value: 0.2)
        m.roughness.contents = NSNumber(value: 0.5)
        m.diffuse.wrapS = .clamp; m.diffuse.wrapT = .clamp
        return m
    }
    private func MSL_backMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = MSL_TextureGenerator.shared.MSL_back()
        m.metalness.contents = NSNumber(value: 0.25)
        m.roughness.contents = NSNumber(value: 0.45)
        return m
    }
    private func MSL_sideMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = UIColor(red: 0.96, green: 0.93, blue: 0.83, alpha: 1)
        m.metalness.contents = NSNumber(value: 0.15)
        m.roughness.contents = NSNumber(value: 0.5)
        return m
    }

    // MARK: - 位置

    func MSL_setBasePosition(_ p: SCNVector3) { basePosition = p; position = p }

    // MARK: - 选中 / 高亮

    /// 选中：放大 1.05、上浮、红色光晕，中等触感。
    func MSL_setSelected(_ on: Bool) {
        if on {
            runAction(.group([.scale(to: 1.05, duration: 0.1),
                              .moveBy(x: 0, y: 0.006, z: 0, duration: 0.1)]))
            MSL_setEmission(UIColor(red: 1.0, green: 0.3, blue: 0.2, alpha: 1), intensity: 0.85)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        } else {
            let restore = SCNAction.group([.scale(to: 1.0, duration: 0.18),
                                           .move(to: basePosition, duration: 0.18)])
            restore.timingMode = .easeOut
            runAction(restore)
            MSL_setEmission(.black, intensity: 0)
        }
    }

    /// 龙息高亮：金色边缘脉冲。
    func MSL_setHinted(_ on: Bool) {
        if on {
            MSL_setEmission(MSL_Theme.goldHi, intensity: 0.6)
            let pulse = CABasicAnimation(keyPath: "intensity")  // 仅装饰，使用 action 模拟
            _ = pulse
            let up = SCNAction.customAction(duration: 0.5) { node, t in
                (node as? MSL_TileNode)?.MSL_setEmission(MSL_Theme.goldHi, intensity: 0.4 + 0.4*CGFloat(t/0.5))
            }
            let down = SCNAction.customAction(duration: 0.5) { node, t in
                (node as? MSL_TileNode)?.MSL_setEmission(MSL_Theme.goldHi, intensity: 0.8 - 0.4*CGFloat(t/0.5))
            }
            runAction(.repeatForever(.sequence([up, down])), forKey: "hintPulse")
        } else {
            removeAction(forKey: "hintPulse")
            MSL_setEmission(.black, intensity: 0)
        }
    }

    func MSL_setEmission(_ color: UIColor, intensity: CGFloat) {
        guard let mats = (geometry as? SCNBox)?.materials else { return }
        for m in mats { m.emission.contents = color; m.emission.intensity = intensity }
    }

    /// 触摸按下放大反馈（点击瞬间）。
    func MSL_press() {
        guard !isLifted else { return }
        isLifted = true
        runAction(.scale(to: 1.05, duration: 0.07))
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
    func MSL_release() {
        guard isLifted else { return }
        isLifted = false
        let a = SCNAction.scale(to: 1.0, duration: 0.18); a.timingMode = .easeOut
        runAction(a)
    }
}

