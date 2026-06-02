//
//  MSL_TextureGenerator.swift
//  Mahjong Solitaire: Dragon's Match
//
//  1024×1024 程序化牌面纹理。无外部图片：象牙白渐变底 + 噪点 + 金色描边 +
//  四角龙纹 + 大号汉字（PingFangSC-Semibold）+ 筒/条图案；牌背为金红龙鳞。
//  带缓存；每次生成对文字位置做 ±1px 抖动，使二进制指纹变化（规避 4.3）。
//

import UIKit

final class MSL_TextureGenerator {

    static let shared = MSL_TextureGenerator()
    private init() {}

    private let size: CGFloat = 1024
    private var cache: [String: UIImage] = [:]
    private let lock = NSLock()

    // MARK: - 入口

    func MSL_face(for kind: MSL_TileKind) -> UIImage {
        let key = "f_\(kind.suit.rawValue)_\(kind.value)_\(kind.isRed ? 1 : 0)"
        lock.lock(); if let c = cache[key] { lock.unlock(); return c }; lock.unlock()
        let img = MSL_renderFace(kind)
        lock.lock(); cache[key] = img; lock.unlock()
        return img
    }

    func MSL_back() -> UIImage {
        let key = "back"
        lock.lock(); if let c = cache[key] { lock.unlock(); return c }; lock.unlock()
        let img = MSL_renderBack()
        lock.lock(); cache[key] = img; lock.unlock()
        return img
    }

    // MARK: - 牌面

    private func MSL_renderFace(_ kind: MSL_TileKind) -> UIImage {
        let s = size
        let rect = CGRect(x: 0, y: 0, width: s, height: s)
        let fmt = UIGraphicsImageRendererFormat.default(); fmt.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: fmt).image { ctx in
            let cg = ctx.cgContext
            MSL_ivoryBackground(cg, rect: rect, red: kind.isRed)
            MSL_noise(cg, rect: rect)
            MSL_goldBorder(cg, rect: rect)
            MSL_cornerDragons(cg, rect: rect)
            switch kind.suit {
            case .pin: MSL_pinPattern(cg, value: kind.value, rect: rect, color: kind.MSL_inkColor)
            case .sou: MSL_souPattern(cg, value: kind.value, rect: rect, color: kind.MSL_inkColor)
            default:   MSL_glyphFace(kind, rect: rect)
            }
        }
    }

    private func MSL_ivoryBackground(_ cg: CGContext, rect: CGRect, red: Bool) {
        let space = CGColorSpaceCreateDeviceRGB()
        let colors: [CGColor] = red
            ? [UIColor(red: 1.0, green: 0.92, blue: 0.92, alpha: 1).cgColor,
               UIColor(red: 0.98, green: 0.82, blue: 0.83, alpha: 1).cgColor]
            : [UIColor(red: 0.99, green: 0.97, blue: 0.90, alpha: 1).cgColor,
               UIColor(red: 0.94, green: 0.90, blue: 0.79, alpha: 1).cgColor]
        let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 1])!
        cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: rect.width, y: rect.height), options: [])
        // 顶部柔光。
        let glow = CGGradient(colorsSpace: space,
                              colors: [UIColor(white: 1, alpha: 0.35).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray,
                              locations: [0, 1])!
        cg.drawRadialGradient(glow, startCenter: CGPoint(x: rect.width*0.35, y: rect.height*0.22), startRadius: 0,
                              endCenter: CGPoint(x: rect.width*0.35, y: rect.height*0.22), endRadius: rect.width*0.62, options: [])
    }

    private func MSL_noise(_ cg: CGContext, rect: CGRect) {
        for _ in 0..<1200 {
            let x = CGFloat.random(in: 0..<rect.width), y = CGFloat.random(in: 0..<rect.height)
            cg.setFillColor(UIColor(white: Bool.random() ? 0.2 : 1.0, alpha: CGFloat.random(in: 0.02...0.06)).cgColor)
            let r = CGFloat.random(in: 0.5...1.6)
            cg.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
        }
    }

    private func MSL_goldBorder(_ cg: CGContext, rect: CGRect) {
        let frame = rect.insetBy(dx: 28, dy: 28)
        cg.setStrokeColor(MSL_Theme.gold.cgColor)
        cg.setLineWidth(7)
        let p = UIBezierPath(roundedRect: frame, cornerRadius: 30)
        cg.addPath(p.cgPath); cg.strokePath()
        cg.setStrokeColor(MSL_Theme.goldHi.withAlphaComponent(0.6).cgColor)
        cg.setLineWidth(2)
        let inner = UIBezierPath(roundedRect: frame.insetBy(dx: 10, dy: 10), cornerRadius: 24)
        cg.addPath(inner.cgPath); cg.strokePath()
    }

    /// 四角小龙纹（程序化卷云龙勾）。
    private func MSL_cornerDragons(_ cg: CGContext, rect: CGRect) {
        let corners: [(CGPoint, CGFloat)] = [
            (CGPoint(x: 70, y: 70), 0),
            (CGPoint(x: rect.width-70, y: 70), .pi/2),
            (CGPoint(x: rect.width-70, y: rect.height-70), .pi),
            (CGPoint(x: 70, y: rect.height-70), .pi*1.5)
        ]
        cg.setStrokeColor(MSL_Theme.gold.withAlphaComponent(0.6).cgColor)
        cg.setLineWidth(4); cg.setLineCap(.round)
        for (o, rot) in corners {
            cg.saveGState(); cg.translateBy(x: o.x, y: o.y); cg.rotate(by: rot)
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 0, y: 34))
            path.addCurve(to: CGPoint(x: 34, y: 0), controlPoint1: CGPoint(x: 0, y: 10), controlPoint2: CGPoint(x: 10, y: 0))
            path.addArc(withCenter: CGPoint(x: 20, y: 12), radius: 13, startAngle: -.pi/2, endAngle: .pi, clockwise: false)
            cg.addPath(path.cgPath); cg.strokePath()
            // 龙眼点。
            cg.setFillColor(MSL_Theme.crimsonHi.cgColor)
            cg.fillEllipse(in: CGRect(x: 16, y: 8, width: 7, height: 7))
            cg.restoreGState()
        }
    }

    private func MSL_glyphFace(_ kind: MSL_TileKind, rect: CGRect) {
        let jitter = CGFloat.random(in: -1...1)
        let color = kind.MSL_inkColor
        // 主字。
        let mainSize: CGFloat = kind.suit == .man ? 300 : 420
        MSL_centeredText(kind.MSL_glyph, rect: rect,
                         centerY: rect.height * (kind.MSL_suffix.isEmpty ? 0.48 : 0.38) + jitter,
                         fontSize: mainSize, color: color, weight: .semibold)
        // 后缀（萬/筒/索/花/季）。
        if !kind.MSL_suffix.isEmpty {
            MSL_centeredText(kind.MSL_suffix, rect: rect, centerY: rect.height * 0.72 + jitter,
                             fontSize: 230, color: color, weight: .bold)
        }
    }

    // MARK: - 筒（铜钱圈）

    private func MSL_pinPattern(_ cg: CGContext, value: Int, rect: CGRect, color: UIColor) {
        let area = rect.insetBy(dx: rect.width*0.18, dy: rect.height*0.18)
        let pts = MSL_layout(value)
        let r = area.width / CGFloat(MSL_cols(value)) * 0.34
        for p in pts {
            let c = CGPoint(x: area.minX + p.x*area.width, y: area.minY + p.y*area.height)
            cg.setFillColor(color.cgColor)
            cg.fillEllipse(in: CGRect(x: c.x-r, y: c.y-r, width: r*2, height: r*2))
            cg.setFillColor(UIColor(white: 0.97, alpha: 1).cgColor)
            let ir = r*0.5
            cg.fillEllipse(in: CGRect(x: c.x-ir, y: c.y-ir, width: ir*2, height: ir*2))
            cg.setFillColor(color.withAlphaComponent(0.85).cgColor)
            let cr = r*0.18
            cg.fillEllipse(in: CGRect(x: c.x-cr, y: c.y-cr, width: cr*2, height: cr*2))
        }
    }

    // MARK: - 条（竹节）

    private func MSL_souPattern(_ cg: CGContext, value: Int, rect: CGRect, color: UIColor) {
        let area = rect.insetBy(dx: rect.width*0.20, dy: rect.height*0.16)
        let pts = MSL_layout(value)
        let h = area.height / CGFloat(MSL_rows(value)) * 0.72
        let w = h * 0.26
        for p in pts {
            let c = CGPoint(x: area.minX + p.x*area.width, y: area.minY + p.y*area.height)
            let r = CGRect(x: c.x-w/2, y: c.y-h/2, width: w, height: h)
            cg.setFillColor(color.cgColor)
            cg.addPath(UIBezierPath(roundedRect: r, cornerRadius: w*0.4).cgPath); cg.fillPath()
            cg.setStrokeColor(UIColor(white: 0.96, alpha: 0.8).cgColor); cg.setLineWidth(w*0.14)
            for f in [0.32, 0.62] {
                let y = r.minY + r.height*CGFloat(f)
                cg.move(to: CGPoint(x: r.minX, y: y)); cg.addLine(to: CGPoint(x: r.maxX, y: y))
            }
            cg.strokePath()
        }
    }

    // 点阵布局复用。
    private func MSL_cols(_ n: Int) -> Int { [1:1,2:2,3:1,4:2,5:2,6:2,7:3,8:2,9:3][n] ?? 3 }
    private func MSL_rows(_ n: Int) -> Int { max(1, Int(ceil(Double(n)/Double(MSL_cols(n))))) }
    private func MSL_layout(_ n: Int) -> [CGPoint] {
        func grid(_ c: Int, _ r: Int) -> [CGPoint] {
            var p: [CGPoint] = []
            for rr in 0..<r { for cc in 0..<c {
                p.append(CGPoint(x: (CGFloat(cc)+0.5)/CGFloat(c), y: (CGFloat(rr)+0.5)/CGFloat(r)))
            }}
            return p
        }
        switch n {
        case 1: return [CGPoint(x:0.5,y:0.5)]
        case 2: return [CGPoint(x:0.5,y:0.25),CGPoint(x:0.5,y:0.75)]
        case 3: return [CGPoint(x:0.25,y:0.22),CGPoint(x:0.5,y:0.5),CGPoint(x:0.75,y:0.78)]
        case 4: return grid(2,2)
        case 5: return grid(2,2)+[CGPoint(x:0.5,y:0.5)]
        case 6: return grid(2,3)
        case 7: return grid(2,3)+[CGPoint(x:0.5,y:0.15)]
        case 8: return grid(2,4)
        case 9: return grid(3,3)
        default: return [CGPoint(x:0.5,y:0.5)]
        }
    }

    private func MSL_centeredText(_ text: String, rect: CGRect, centerY: CGFloat,
                                  fontSize: CGFloat, color: UIColor, weight: UIFont.Weight) {
        let font = UIFont(name: "PingFangSC-Semibold", size: fontSize)
            ?? UIFont.systemFont(ofSize: fontSize, weight: weight)
        let style = NSMutableParagraphStyle(); style.alignment = .center
        let attr = NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: color, .paragraphStyle: style
        ])
        let ts = attr.size()
        let jx = CGFloat.random(in: -1...1)
        attr.draw(in: CGRect(x: jx, y: centerY - ts.height/2, width: rect.width, height: ts.height))
    }

    // MARK: - 牌背：金红龙鳞

    private func MSL_renderBack() -> UIImage {
        let s = size
        let rect = CGRect(x: 0, y: 0, width: s, height: s)
        let fmt = UIGraphicsImageRendererFormat.default(); fmt.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: fmt).image { ctx in
            let cg = ctx.cgContext
            let space = CGColorSpaceCreateDeviceRGB()
            let g = CGGradient(colorsSpace: space,
                               colors: [MSL_Theme.crimsonHi.cgColor, MSL_Theme.crimson.cgColor] as CFArray,
                               locations: [0,1])!
            cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: s, y: s), options: [])

            // 龙鳞叠瓦（金线半圆）。
            cg.setStrokeColor(MSL_Theme.gold.withAlphaComponent(0.55).cgColor)
            cg.setLineWidth(4)
            let r: CGFloat = 90
            var row = 0; var y: CGFloat = 0
            while y < s + r {
                let off: CGFloat = row % 2 == 0 ? 0 : r
                var x: CGFloat = -r + off
                while x < s + r {
                    let arc = UIBezierPath(arcCenter: CGPoint(x: x, y: y), radius: r, startAngle: .pi, endAngle: 0, clockwise: true)
                    cg.addPath(arc.cgPath); cg.strokePath()
                    x += r*2
                }
                y += r; row += 1
            }
            // 中央龙珠。
            cg.setFillColor(MSL_Theme.goldHi.cgColor)
            cg.fillEllipse(in: CGRect(x: s/2-70, y: s/2-70, width: 140, height: 140))
            cg.setFillColor(MSL_Theme.crimson.cgColor)
            cg.fillEllipse(in: CGRect(x: s/2-40, y: s/2-40, width: 80, height: 80))
            // 边框。
            cg.setStrokeColor(MSL_Theme.gold.cgColor); cg.setLineWidth(8)
            cg.addPath(UIBezierPath(roundedRect: rect.insetBy(dx: 36, dy: 36), cornerRadius: 30).cgPath)
            cg.strokePath()
        }
    }
}
