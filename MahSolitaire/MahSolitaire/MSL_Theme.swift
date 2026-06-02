//
//  MSL_Theme.swift
//  Mahjong Solitaire: Dragon's Match
//
//  东方龙主题配色与通用程序化视图（龙鳞背景、龙形雕塑剪影）。无外部资源。
//

import UIKit

enum MSL_Theme {
    static let crimson   = UIColor(red: 0.42, green: 0.05, blue: 0.07, alpha: 1)   // 深红
    static let crimsonHi = UIColor(red: 0.62, green: 0.10, blue: 0.10, alpha: 1)
    static let gold      = UIColor(red: 0.90, green: 0.74, blue: 0.34, alpha: 1)   // 鎏金
    static let goldHi    = UIColor(red: 1.00, green: 0.89, blue: 0.55, alpha: 1)
    static let jade      = UIColor(red: 0.22, green: 0.55, blue: 0.46, alpha: 1)   // 琉璃玉
    static let ink       = UIColor(red: 0.10, green: 0.08, blue: 0.09, alpha: 1)
    static let parchment = UIColor(red: 0.96, green: 0.92, blue: 0.82, alpha: 1)
}

/// 深红渐变 + 动态龙鳞纹理闪烁背景。
final class MSL_DragonScaleBackgroundView: UIView {

    private let shimmer = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = MSL_Theme.crimson
        layer.addSublayer(shimmer)
        shimmer.colors = [UIColor(white: 1, alpha: 0).cgColor,
                          MSL_Theme.gold.withAlphaComponent(0.10).cgColor,
                          UIColor(white: 1, alpha: 0).cgColor]
        shimmer.startPoint = CGPoint(x: 0, y: 0)
        shimmer.endPoint = CGPoint(x: 1, y: 1)
        let anim = CABasicAnimation(keyPath: "locations")
        anim.fromValue = [-0.4, -0.2, 0.0]
        anim.toValue = [1.0, 1.2, 1.4]
        anim.duration = 5.0
        anim.repeatCount = .infinity
        shimmer.locations = [0, 0.5, 1]
        shimmer.add(anim, forKey: "shimmer")
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        shimmer.frame = bounds
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        // 背景竖向渐变。
        let space = CGColorSpaceCreateDeviceRGB()
        let g = CGGradient(colorsSpace: space,
                           colors: [MSL_Theme.crimsonHi.cgColor,
                                    MSL_Theme.crimson.cgColor,
                                    MSL_Theme.ink.cgColor] as CFArray,
                           locations: [0, 0.55, 1])!
        cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: rect.height), options: [])

        // 龙鳞：交错半圆叠瓦纹。
        MSL_drawScales(cg, rect: rect)
    }

    private func MSL_drawScales(_ cg: CGContext, rect: CGRect) {
        let r: CGFloat = 26
        cg.setStrokeColor(MSL_Theme.gold.withAlphaComponent(0.12).cgColor)
        cg.setLineWidth(1.2)
        var row = 0
        var y: CGFloat = 0
        while y < rect.height + r {
            let offset: CGFloat = (row % 2 == 0) ? 0 : r
            var x: CGFloat = -r + offset
            while x < rect.width + r {
                let arc = UIBezierPath(arcCenter: CGPoint(x: x, y: y),
                                       radius: r, startAngle: .pi, endAngle: 0, clockwise: true)
                cg.addPath(arc.cgPath)
                cg.strokePath()
                x += r * 2
            }
            y += r
            row += 1
        }
    }
}

/// 龙形雕塑剪影（程序化简笔，用于标题两侧）。
final class MSL_DragonSculptureView: UIView {
    var mirrored: Bool = false { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) { super.init(frame: frame); backgroundColor = .clear }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        if mirrored { cg.translateBy(x: rect.width, y: 0); cg.scaleBy(x: -1, y: 1) }

        // 鎏金描边的龙身（S 形曲线 + 头部 + 龙须）。
        cg.setStrokeColor(MSL_Theme.gold.cgColor)
        cg.setFillColor(MSL_Theme.gold.withAlphaComponent(0.85).cgColor)
        cg.setLineWidth(3)
        cg.setLineCap(.round)

        let body = UIBezierPath()
        body.move(to: CGPoint(x: rect.width * 0.2, y: rect.height * 0.9))
        body.addCurve(to: CGPoint(x: rect.width * 0.7, y: rect.height * 0.45),
                      controlPoint1: CGPoint(x: rect.width * 0.1, y: rect.height * 0.6),
                      controlPoint2: CGPoint(x: rect.width * 0.55, y: rect.height * 0.7))
        body.addCurve(to: CGPoint(x: rect.width * 0.55, y: rect.height * 0.12),
                      controlPoint1: CGPoint(x: rect.width * 0.85, y: rect.height * 0.25),
                      controlPoint2: CGPoint(x: rect.width * 0.7, y: rect.height * 0.1))
        cg.addPath(body.cgPath)
        cg.strokePath()

        // 龙头（椭圆 + 角 + 须）。
        let head = CGRect(x: rect.width * 0.42, y: rect.height * 0.06, width: rect.width * 0.26, height: rect.height * 0.18)
        cg.fillEllipse(in: head)
        // 角。
        cg.move(to: CGPoint(x: head.midX, y: head.minY))
        cg.addLine(to: CGPoint(x: head.midX + 8, y: head.minY - 16))
        cg.strokePath()
        // 龙须。
        cg.move(to: CGPoint(x: head.minX, y: head.midY))
        cg.addQuadCurve(to: CGPoint(x: head.minX - 22, y: head.midY + 16),
                        control: CGPoint(x: head.minX - 16, y: head.midY - 6))
        cg.strokePath()

        // 鳞片点缀。
        cg.setFillColor(MSL_Theme.goldHi.withAlphaComponent(0.7).cgColor)
        for t in stride(from: 0.25, through: 0.8, by: 0.12) {
            let p = body.MSL_point(at: CGFloat(t), rect: rect)
            cg.fillEllipse(in: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6))
        }
    }
}

private extension UIBezierPath {
    /// 近似取曲线进度点（仅用于装饰，足够近似）。
    func MSL_point(at t: CGFloat, rect: CGRect) -> CGPoint {
        // 简化：沿 body 的近似 S 形参数化。
        let x = rect.width * (0.2 + 0.5 * t)
        let y = rect.height * (0.9 - 0.7 * t)
        return CGPoint(x: x, y: y)
    }
}

/// 游戏内沉静深色毡布背景：深墨绿渐变 + 中心微亮 + 四周暗角。让牌面突出、点击清晰。
final class MSL_FeltBackgroundView: UIView {
    override init(frame: CGRect) { super.init(frame: frame); backgroundColor = MSL_Theme.ink }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() { super.layoutSubviews(); setNeedsDisplay() }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        let space = CGColorSpaceCreateDeviceRGB()
        // 深墨绿 → 近黑的竖向渐变（毡布感）。
        let base = CGGradient(colorsSpace: space,
                              colors: [UIColor(red: 0.09, green: 0.16, blue: 0.13, alpha: 1).cgColor,
                                       UIColor(red: 0.05, green: 0.09, blue: 0.08, alpha: 1).cgColor] as CFArray,
                              locations: [0, 1])!
        cg.drawLinearGradient(base, start: .zero, end: CGPoint(x: 0, y: rect.height), options: [])
        // 中心柔光，聚焦牌区。
        let glow = CGGradient(colorsSpace: space,
                              colors: [UIColor(white: 1, alpha: 0.06).cgColor,
                                       UIColor(white: 1, alpha: 0).cgColor] as CFArray,
                              locations: [0, 1])!
        let c = CGPoint(x: rect.midX, y: rect.midY)
        cg.drawRadialGradient(glow, startCenter: c, startRadius: 0,
                              endCenter: c, endRadius: max(rect.width, rect.height) * 0.55, options: [])
        // 四周暗角。
        let vignette = CGGradient(colorsSpace: space,
                                  colors: [UIColor.clear.cgColor,
                                           UIColor.black.withAlphaComponent(0.45).cgColor] as CFArray,
                                  locations: [0.6, 1])!
        cg.drawRadialGradient(vignette, startCenter: c, startRadius: 0,
                              endCenter: c, endRadius: max(rect.width, rect.height) * 0.72, options: [])
    }
}
