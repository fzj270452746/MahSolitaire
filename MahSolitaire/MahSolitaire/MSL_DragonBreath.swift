//
//  MSL_DragonBreath.swift
//  Mahjong Solitaire: Dragon's Match
//
//  龙息系统。每局初始 3 次；连续消除 5 对额外 +1（上限 5）。
//  两种用途：① 高亮当前所有自由可选牌；② 洗牌（重排剩余牌，保持可解）。
//

import Foundation

enum MSL_DragonBreathMode {
    case hint      // 高亮可选牌
    case shuffle   // 洗牌
}

/// 龙息计数与连击的纯数据管理（值类型，便于回溯快照）。
struct MSL_DragonBreath: Codable {

    static let MSL_initialCharges = 3
    static let MSL_maxCharges = 5
    static let MSL_comboForBonus = 5   // 连续消除 5 对 +1 次

    private(set) var charges: Int = MSL_initialCharges
    private(set) var comboCount: Int = 0       // 当前连续消除计数
    private(set) var totalUses: Int = 0        // 本局已用次数（成就用）

    var MSL_canUse: Bool { charges > 0 }

    /// 一次成功消除 → 推进连击；满阈值则奖励一次龙息。返回是否触发了奖励。
    @discardableResult
    mutating func MSL_onMatchCleared() -> Bool {
        comboCount += 1
        if comboCount % MSL_DragonBreath.MSL_comboForBonus == 0 {
            if charges < MSL_DragonBreath.MSL_maxCharges {
                charges += 1
                return true
            }
        }
        return false
    }

    /// 配对失败 / 选错 → 连击中断。
    mutating func MSL_breakCombo() {
        comboCount = 0
    }

    /// 消耗一次龙息。成功返回 true。
    @discardableResult
    mutating func MSL_consume() -> Bool {
        guard charges > 0 else { return false }
        charges -= 1
        totalUses += 1
        return true
    }
}
