//
//  MSL_TimeRewind.swift
//  Mahjong Solitaire: Dragon's Match
//
//  时间回溯系统。借助 ECS World 为值类型的特性，对每步操作前的整盘状态做快照入栈，
//  撤销即弹栈恢复。每局首次回溯免费，之后消耗金币。
//

import Foundation

/// 一次可回溯的快照：World + 龙息状态 + 步数。
struct MSL_RewindSnapshot {
    let world: MSL_World
    let breath: MSL_DragonBreath
    let moveIndex: Int
}

struct MSL_TimeRewind {

    static let MSL_freeRewindsPerGame = 1
    static let MSL_coinCostPerRewind = 50

    private(set) var stack: [MSL_RewindSnapshot] = []
    private(set) var freeUsed: Int = 0
    private(set) var paidUses: Int = 0

    /// 在执行一步“可撤销操作”前调用，压入当前状态。
    mutating func MSL_push(world: MSL_World, breath: MSL_DragonBreath, moveIndex: Int) {
        stack.append(MSL_RewindSnapshot(world: world, breath: breath, moveIndex: moveIndex))
        // 限制栈深，避免无限增长（保留最近 64 步）。
        if stack.count > 64 { stack.removeFirst(stack.count - 64) }
    }

    var MSL_canRewind: Bool { !stack.isEmpty }

    /// 本次回溯是否免费。
    var MSL_nextIsFree: Bool { freeUsed < MSL_TimeRewind.MSL_freeRewindsPerGame }

    /// 执行一次回溯。免费或扣币由调用方根据 coins 决定；此处仅弹栈与计数。
    /// 返回恢复的快照（nil 表示无可回溯）。
    mutating func MSL_pop(payingWithCoins paying: Bool) -> MSL_RewindSnapshot? {
        guard let snap = stack.popLast() else { return nil }
        if paying { paidUses += 1 } else { freeUsed += 1 }
        return snap
    }

    mutating func MSL_reset() {
        stack.removeAll(); freeUsed = 0; paidUses = 0
    }
}
