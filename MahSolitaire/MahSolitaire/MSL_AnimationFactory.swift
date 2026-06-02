//
//  MSL_AnimationFactory.swift
//  Mahjong Solitaire: Dragon's Match
//
//  东方龙主题动画工厂。全部以 Core Animation / CAEmitterLayer / SceneKit 程序化生成，
//  无外部资源：龙息火焰波、配对爆炸龙鳞粒子、洗牌旋转、通关龙飞天 + 烟花、震动。
//

import UIKit
import SceneKit

enum MSL_AnimationFactory {

    // MARK: - 震动

    static func MSL_impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
    static func MSL_notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }

    // MARK: - 龙息火焰波（全屏扫过）

    static func MSL_dragonBreathWave(in view: UIView, completion: (() -> Void)? = nil) {
        let wave = CAGradientLayer()
        let w = view.bounds.width, h = view.bounds.height
        wave.frame = CGRect(x: -w, y: 0, width: w, height: h)
        wave.colors = [UIColor.clear.cgColor,
                       UIColor(red: 1.0, green: 0.55, blue: 0.1, alpha: 0.7).cgColor,
                       UIColor(red: 1.0, green: 0.85, blue: 0.3, alpha: 0.85).cgColor,
                       UIColor(red: 1.0, green: 0.55, blue: 0.1, alpha: 0.7).cgColor,
                       UIColor.clear.cgColor]
        wave.startPoint = CGPoint(x: 0, y: 0.5)
        wave.endPoint = CGPoint(x: 1, y: 0.5)
        wave.locations = [0, 0.35, 0.5, 0.65, 1]
        view.layer.addSublayer(wave)

        // 火花粒子伴随。
        let emitter = CAEmitterLayer()
        emitter.emitterShape = .line
        emitter.emitterPosition = CGPoint(x: 0, y: h/2)
        emitter.emitterSize = CGSize(width: 1, height: h)
        let spark = CAEmitterCell()
        spark.contents = MSL_softCircle(18, UIColor(red: 1, green: 0.7, blue: 0.2, alpha: 1)).cgImage
        spark.birthRate = 300; spark.lifetime = 0.8; spark.velocity = 180; spark.velocityRange = 80
        spark.emissionRange = .pi/3; spark.scale = 0.4; spark.scaleSpeed = -0.3; spark.alphaSpeed = -1.2
        emitter.emitterCells = [spark]
        view.layer.addSublayer(emitter)

        let move = CABasicAnimation(keyPath: "position.x")
        move.fromValue = -w/2; move.toValue = w*1.5; move.duration = 0.6
        move.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        wave.add(move, forKey: "wave")

        let movEmit = CABasicAnimation(keyPath: "emitterPosition.x")
        movEmit.fromValue = 0; movEmit.toValue = w; movEmit.duration = 0.6
        emitter.add(movEmit, forKey: "e")

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            wave.removeFromSuperlayer()
            emitter.birthRate = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { emitter.removeFromSuperlayer() }
            completion?()
        }
    }

    // MARK: - 配对爆炸（龙鳞/花瓣碎片）

    /// 在屏幕坐标 point 处爆开金红龙鳞粒子。
    static func MSL_matchBurst(at point: CGPoint, in view: UIView) {
        let emitter = CAEmitterLayer()
        emitter.emitterShape = .point
        emitter.emitterPosition = point
        let scale = CAEmitterCell()
        scale.contents = MSL_scaleShard().cgImage
        scale.birthRate = 220; scale.lifetime = 1.1
        scale.velocity = 220; scale.velocityRange = 120
        scale.emissionRange = .pi*2; scale.yAcceleration = 380
        scale.spin = 6; scale.spinRange = 8
        scale.scale = 0.5; scale.scaleRange = 0.4; scale.alphaSpeed = -0.9
        emitter.emitterCells = [scale]
        view.layer.addSublayer(emitter)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { emitter.birthRate = 0 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { emitter.removeFromSuperlayer() }
    }

    // MARK: - 配对失败红晕

    static func MSL_mismatchFlash(in view: UIView) {
        let flash = UIView(frame: view.bounds)
        flash.backgroundColor = UIColor.red.withAlphaComponent(0)
        flash.isUserInteractionEnabled = false
        view.addSubview(flash)
        MSL_notify(.error)
        UIView.animate(withDuration: 0.1, animations: { flash.backgroundColor = UIColor.red.withAlphaComponent(0.18) }) { _ in
            UIView.animate(withDuration: 0.25, animations: { flash.backgroundColor = UIColor.red.withAlphaComponent(0) }) { _ in
                flash.removeFromSuperview()
            }
        }
    }

    // MARK: - 牌飞出（配对成功，两张分别向上/下飞离）

    static func MSL_flyOut(node: SCNNode, up: Bool, completion: @escaping () -> Void) {
        let dir: Float = up ? 1 : -1
        let move = SCNAction.moveBy(x: 0, y: CGFloat(dir) * 0.2, z: 0, duration: 0.35)
        let spin = SCNAction.rotateBy(x: CGFloat.random(in: -3...3), y: CGFloat.random(in: -3...3), z: 0, duration: 0.35)
        let fade = SCNAction.fadeOut(duration: 0.35)
        let group = SCNAction.group([move, spin, fade])
        group.timingMode = .easeIn
        node.runAction(group) { completion() }
    }

    // MARK: - 通关：龙飞天 + 烟花

    static func MSL_victory(in view: UIView) {
        MSL_notify(.success)
        // 底部升起的龙形粒子流。
        let dragon = CAEmitterLayer()
        dragon.emitterShape = .point
        dragon.emitterPosition = CGPoint(x: view.bounds.midX, y: view.bounds.maxY)
        let scale = CAEmitterCell()
        scale.contents = MSL_scaleShard().cgImage
        scale.birthRate = 120; scale.lifetime = 3.0
        scale.velocity = 320; scale.velocityRange = 80
        scale.emissionLongitude = -.pi/2; scale.emissionRange = .pi/6
        scale.spin = 4; scale.spinRange = 6; scale.scale = 0.6; scale.scaleRange = 0.4
        scale.alphaSpeed = -0.3
        dragon.emitterCells = [scale]
        view.layer.addSublayer(dragon)

        // 顶部烟花数处。
        for _ in 0..<5 {
            let fx = CGFloat.random(in: view.bounds.width*0.2...view.bounds.width*0.8)
            let fy = CGFloat.random(in: view.bounds.height*0.2...view.bounds.height*0.45)
            DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 0.2...1.4)) {
                MSL_firework(at: CGPoint(x: fx, y: fy), in: view)
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { dragon.birthRate = 0 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { dragon.removeFromSuperlayer() }
    }

    private static func MSL_firework(at point: CGPoint, in view: UIView) {
        let e = CAEmitterLayer()
        e.emitterShape = .point; e.emitterPosition = point
        let cell = CAEmitterCell()
        let colors = [UIColor(red:1,green:0.8,blue:0.3,alpha:1), UIColor(red:1,green:0.4,blue:0.3,alpha:1), MSL_Theme.goldHi]
        cell.contents = MSL_softCircle(14, colors.randomElement()!).cgImage
        cell.birthRate = 500; cell.lifetime = 1.4; cell.velocity = 220; cell.velocityRange = 80
        cell.emissionRange = .pi*2; cell.yAcceleration = 120; cell.scale = 0.5; cell.scaleSpeed = -0.3; cell.alphaSpeed = -0.7
        e.emitterCells = [cell]
        view.layer.addSublayer(e)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { e.birthRate = 0 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { e.removeFromSuperlayer() }
    }

    // MARK: - 横幅文字

    static func MSL_banner(_ text: String, in view: UIView, color: UIColor = .white) {
        let label = UILabel()
        label.text = text
        label.font = UIFont.systemFont(ofSize: 40, weight: .heavy)
        label.textColor = color
        label.textAlignment = .center
        label.alpha = 0
        label.layer.shadowColor = UIColor.black.cgColor; label.layer.shadowRadius = 8
        label.layer.shadowOpacity = 0.8; label.layer.shadowOffset = .zero
        label.sizeToFit()
        label.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY * 0.55)
        label.transform = CGAffineTransform(scaleX: 0.5, y: 0.5)
        view.addSubview(label)
        UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.55, initialSpringVelocity: 0.6, animations: {
            label.alpha = 1; label.transform = .identity
        }) { _ in
            UIView.animate(withDuration: 0.4, delay: 0.6, options: [], animations: {
                label.alpha = 0; label.transform = CGAffineTransform(translationX: 0, y: -26)
            }) { _ in label.removeFromSuperview() }
        }
    }

    // MARK: - 程序化贴图

    static func MSL_scaleShard() -> UIImage {
        let size = CGSize(width: 26, height: 30)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            // 龙鳞片：上圆下尖。
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 13, y: 30))
            p.addCurve(to: CGPoint(x: 26, y: 11), controlPoint1: CGPoint(x: 24, y: 26), controlPoint2: CGPoint(x: 26, y: 18))
            p.addArc(withCenter: CGPoint(x: 13, y: 11), radius: 13, startAngle: 0, endAngle: .pi, clockwise: false)
            p.addCurve(to: CGPoint(x: 13, y: 30), controlPoint1: CGPoint(x: 0, y: 18), controlPoint2: CGPoint(x: 2, y: 26))
            cg.addPath(p.cgPath)
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [MSL_Theme.goldHi.cgColor, MSL_Theme.crimsonHi.cgColor] as CFArray,
                               locations: [0,1])!
            cg.saveGState(); cg.addPath(p.cgPath); cg.clip()
            cg.drawLinearGradient(g, start: CGPoint(x: 13, y: 0), end: CGPoint(x: 13, y: 30), options: [])
            cg.restoreGState()
            cg.addPath(p.cgPath); cg.setStrokeColor(MSL_Theme.gold.cgColor); cg.setLineWidth(1); cg.strokePath()
        }
    }

    static func MSL_softCircle(_ d: CGFloat, _ color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: d, height: d)).image { ctx in
            let cg = ctx.cgContext
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [color.withAlphaComponent(0.95).cgColor, color.withAlphaComponent(0).cgColor] as CFArray,
                               locations: [0,1])!
            cg.drawRadialGradient(g, startCenter: CGPoint(x: d/2, y: d/2), startRadius: 0,
                                  endCenter: CGPoint(x: d/2, y: d/2), endRadius: d/2, options: [])
        }
    }
}
