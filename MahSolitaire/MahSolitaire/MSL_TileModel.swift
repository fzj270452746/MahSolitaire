//
//  MSL_TileModel.swift
//  Mahjong Solitaire: Dragon's Match
//
//  牌的数据模型与牌池。接龙消除规则下，关键是「matchKey」：两张牌当且仅当
//  matchKey 相同即可配对。普通牌 matchKey = 自身花色点数；花牌组内互配，季牌组内互配。
//

import UIKit

/// 花色。
enum MSL_Suit: Int, Codable, CaseIterable {
    case man = 0   // 万
    case pin       // 筒
    case sou       // 条
    case wind      // 风牌（东南西北）
    case dragon    // 三元牌（中发白）
    case flower    // 花牌（春夏秋冬）—— 组内互配
    case season    // 季牌（梅兰竹菊）—— 组内互配
}

/// 一种牌的定义：matchKey 决定可配对性；face 决定显示。
struct MSL_TileKind: Codable, Hashable {
    let suit: MSL_Suit
    /// 数牌 1...9；风 1...4；三元 1...3；花/季 1...4。
    let value: Int
    /// 配对键。花/季同组共享一个键；其余唯一。
    let matchKey: Int
    /// 是否赤宝牌（红五，视觉特殊）。
    let isRed: Bool

    init(suit: MSL_Suit, value: Int, isRed: Bool = false) {
        self.suit = suit
        self.value = value
        self.isRed = isRed
        switch suit {
        case .flower: self.matchKey = 9000           // 所有花牌同键
        case .season: self.matchKey = 9001           // 所有季牌同键
        default:      self.matchKey = suit.rawValue * 100 + value
        }
    }

    func MSL_matches(_ other: MSL_TileKind) -> Bool { matchKey == other.matchKey }

    // MARK: - 显示

    /// 牌面主字形。
    var MSL_glyph: String {
        switch suit {
        case .man, .pin, .sou: return MSL_cn(value)
        case .wind:   return ["", "E", "S", "W", "N"][value]
        case .dragon: return ["", "Red", "Green", "White"][value]
        case .flower: return ["", "Spring", "Summer", "Autumn", "Winter"][value]
        case .season: return ["", "Plum", "Orchid", "Bamboo", "Chrys"][value]
        }
    }

    /// 副标注（花色名/数牌后缀）。
    var MSL_suffix: String {
        switch suit {
        case .man: return "Char"
        case .pin: return "Dot"
        case .sou: return "Bam"
        case .wind, .dragon: return ""
        case .flower: return "Flower"
        case .season: return "Season"
        }
    }

    /// 主色：万/风/中为红，发为绿，筒/条/白/花季按主题，赤宝牌红。
    var MSL_inkColor: UIColor {
        if isRed { return UIColor(red: 0.82, green: 0.12, blue: 0.14, alpha: 1) }
        switch suit {
        case .man:    return UIColor(red: 0.74, green: 0.11, blue: 0.13, alpha: 1)
        case .pin:    return UIColor(red: 0.13, green: 0.34, blue: 0.62, alpha: 1)
        case .sou:    return UIColor(red: 0.12, green: 0.46, blue: 0.22, alpha: 1)
        case .wind:   return UIColor(red: 0.20, green: 0.20, blue: 0.24, alpha: 1)
        case .dragon:
            switch value {
            case 1: return UIColor(red: 0.74, green: 0.11, blue: 0.13, alpha: 1) // 中红
            case 2: return UIColor(red: 0.10, green: 0.50, blue: 0.24, alpha: 1) // 发绿
            default: return UIColor(red: 0.20, green: 0.22, blue: 0.28, alpha: 1) // 白
            }
        case .flower: return UIColor(red: 0.80, green: 0.42, blue: 0.12, alpha: 1)
        case .season: return UIColor(red: 0.50, green: 0.30, blue: 0.62, alpha: 1)
        }
    }

    private func MSL_cn(_ n: Int) -> String {
        String(n)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - 牌池（配对单元）

/// 一对待放置的牌：matchKey 相同的两张，各自的 face 可不同（花/季用于视觉变化）。
struct MSL_TilePair {
    let a: MSL_TileKind
    let b: MSL_TileKind
}

enum MSL_TilePool {

    /// 标准 144 张 = 72 对的配对池。
    /// 34 种基础牌各 4 张（=2 对）+ 花牌 4 张（2 对）+ 季牌 4 张（2 对）。
    static func MSL_standardPairs() -> [MSL_TilePair] {
        var pairs: [MSL_TilePair] = []

        func numberKind(_ s: MSL_Suit, _ v: Int, red: Bool = false) -> MSL_TileKind {
            MSL_TileKind(suit: s, value: v, isRed: red)
        }

        // 万/筒/条 1..9：每种 2 对，其中五为一张赤（仅一对中的一张设红，视觉点缀）。
        for suit in [MSL_Suit.man, .pin, .sou] {
            for v in 1...9 {
                let redFirst = (v == 5)
                pairs.append(MSL_TilePair(a: numberKind(suit, v, red: redFirst),
                                          b: numberKind(suit, v)))
                pairs.append(MSL_TilePair(a: numberKind(suit, v),
                                          b: numberKind(suit, v)))
            }
        }
        // 风牌 东南西北：每种 2 对。
        for v in 1...4 {
            pairs.append(MSL_TilePair(a: numberKind(.wind, v), b: numberKind(.wind, v)))
            pairs.append(MSL_TilePair(a: numberKind(.wind, v), b: numberKind(.wind, v)))
        }
        // 三元 中发白：每种 2 对。
        for v in 1...3 {
            pairs.append(MSL_TilePair(a: numberKind(.dragon, v), b: numberKind(.dragon, v)))
            pairs.append(MSL_TilePair(a: numberKind(.dragon, v), b: numberKind(.dragon, v)))
        }
        // 花牌 春夏秋冬（组内互配）：2 对，面值各异以增加视觉变化。
        pairs.append(MSL_TilePair(a: numberKind(.flower, 1), b: numberKind(.flower, 2)))
        pairs.append(MSL_TilePair(a: numberKind(.flower, 3), b: numberKind(.flower, 4)))
        // 季牌 梅兰竹菊：2 对。
        pairs.append(MSL_TilePair(a: numberKind(.season, 1), b: numberKind(.season, 2)))
        pairs.append(MSL_TilePair(a: numberKind(.season, 3), b: numberKind(.season, 4)))

        return pairs
    }

    /// 为任意（偶数）槽位数构造足量配对池：先用标准池，不足则循环补充。
    static func MSL_pairs(forSlotCount count: Int) -> [MSL_TilePair] {
        precondition(count % 2 == 0, "The number of slots must be even")
        let need = count / 2
        let base = MSL_standardPairs()
        if base.count >= need { return Array(base.shuffled().prefix(need)) }
        // 不足：循环补充（保持可配对性，仅影响牌种丰富度）。
        var out: [MSL_TilePair] = []
        var i = 0
        while out.count < need {
            out.append(base[i % base.count]); i += 1
        }
        return out.shuffled()
    }
}
