//
//  MSL_MatchEngine.swift
//  Mahjong Solitaire: Dragon's Match
//
//  匹配引擎（System 层）。以纯函数操作 MSL_World：自由牌检测、选牌、配对消除、
//  提示可消对、死局检测。不持有可变状态，便于「时间回溯」对 World 做快照。
//

import Foundation

/// 一次配对尝试的结果。
enum MSL_MatchResult {
    case removed(MSL_Entity, MSL_Entity)   // 成功消除两张
    case selected(MSL_Entity)              // 仅选中（等待第二张）
    case deselected(MSL_Entity)            // 取消选中
    case mismatch(MSL_Entity, MSL_Entity)  // 选中两张但不匹配
    case notSelectable(MSL_Entity)         // 该牌当前不可选
}

enum MSL_MatchEngine {

    // MARK: - 盘面查询

    /// 仍在盘上的槽位集合（未消除）。
    static func MSL_presentSlots(_ world: MSL_World) -> Set<MSL_Slot> {
        var set = Set<MSL_Slot>()
        for (e, state) in world.MSL_pairs(MSL_StateComponent.self) where !state.isRemoved {
            if let g = world.MSL_get(MSL_GridComponent.self, for: e) {
                set.insert(MSL_Slot(layer: g.layer, x: g.x, y: g.y))
            }
        }
        return set
    }

    /// 槽位 → 实体 映射（仅未消除）。
    static func MSL_slotEntityMap(_ world: MSL_World) -> [MSL_Slot: MSL_Entity] {
        var map: [MSL_Slot: MSL_Entity] = [:]
        for (e, state) in world.MSL_pairs(MSL_StateComponent.self) where !state.isRemoved {
            if let g = world.MSL_get(MSL_GridComponent.self, for: e) {
                map[MSL_Slot(layer: g.layer, x: g.x, y: g.y)] = e
            }
        }
        return map
    }

    /// 某实体当前是否自由可选。
    static func MSL_isSelectable(_ entity: MSL_Entity, in world: MSL_World) -> Bool {
        guard let state = world.MSL_get(MSL_StateComponent.self, for: entity), !state.isRemoved,
              let g = world.MSL_get(MSL_GridComponent.self, for: entity) else { return false }
        let present = MSL_presentSlots(world)
        return MSL_BoardManager.MSL_isFree(MSL_Slot(layer: g.layer, x: g.x, y: g.y), in: present)
    }

    /// 所有当前自由可选的实体。
    static func MSL_selectableEntities(_ world: MSL_World) -> [MSL_Entity] {
        let present = MSL_presentSlots(world)
        let freeSlots = Set(MSL_BoardManager.MSL_freeSlots(in: present))
        let map = MSL_slotEntityMap(world)
        return freeSlots.compactMap { map[$0] }.sorted { $0.id < $1.id }
    }

    /// 剩余牌数。
    static func MSL_remainingCount(_ world: MSL_World) -> Int {
        world.MSL_pairs(MSL_StateComponent.self).filter { !$0.1.isRemoved }.count
    }

    static func MSL_isCleared(_ world: MSL_World) -> Bool {
        MSL_remainingCount(world) == 0
    }

    // MARK: - 选牌 / 配对

    /// 处理点击某张牌：根据当前是否已有选中牌，返回结果并产出新 World。
    /// 调用方负责据 result 播放动画。
    static func MSL_tap(_ entity: MSL_Entity, world: MSL_World) -> (MSL_World, MSL_MatchResult) {
        var w = world
        guard MSL_isSelectable(entity, in: w) else {
            return (w, .notSelectable(entity))
        }

        // 找当前已选中的牌（最多一张）。
        let currentlySelected = w.MSL_pairs(MSL_StateComponent.self)
            .first(where: { $0.1.isSelected && !$0.1.isRemoved })?.0

        if let sel = currentlySelected {
            if sel.id == entity.id {
                // 再次点击同一张：取消选中。
                MSL_setSelected(false, on: sel, in: &w)
                return (w, .deselected(sel))
            }
            // 已有一张选中，判断是否匹配。
            let k1 = w.MSL_get(MSL_KindComponent.self, for: sel)?.kind
            let k2 = w.MSL_get(MSL_KindComponent.self, for: entity)?.kind
            if let k1 = k1, let k2 = k2, k1.MSL_matches(k2) {
                // 匹配：两张消除。
                MSL_setRemoved(on: sel, in: &w)
                MSL_setRemoved(on: entity, in: &w)
                MSL_setSelected(false, on: sel, in: &w)
                return (w, .removed(sel, entity))
            } else {
                // 不匹配：取消旧选中，改选新点。
                MSL_setSelected(false, on: sel, in: &w)
                MSL_setSelected(true, on: entity, in: &w)
                return (w, .mismatch(sel, entity))
            }
        } else {
            // 无选中：选中本张。
            MSL_setSelected(true, on: entity, in: &w)
            return (w, .selected(entity))
        }
    }

    // MARK: - 提示 / 死局

    /// 返回一对可消除的自由牌（提示用）。无解返回 nil。
    static func MSL_findHintPair(_ world: MSL_World) -> (MSL_Entity, MSL_Entity)? {
        let frees = MSL_selectableEntities(world)
        for i in 0..<frees.count {
            guard let ki = world.MSL_get(MSL_KindComponent.self, for: frees[i])?.kind else { continue }
            for j in (i+1)..<frees.count {
                guard let kj = world.MSL_get(MSL_KindComponent.self, for: frees[j])?.kind else { continue }
                if ki.MSL_matches(kj) { return (frees[i], frees[j]) }
            }
        }
        return nil
    }

    /// 是否存在可行的消除（用于死局检测）。
    static func MSL_hasAvailableMove(_ world: MSL_World) -> Bool {
        MSL_findHintPair(world) != nil
    }

    // MARK: - 高亮（龙息·提示）

    static func MSL_setHintAll(_ on: Bool, world: MSL_World) -> MSL_World {
        var w = world
        let targets = on ? MSL_selectableEntities(w) : w.MSL_query(MSL_StateComponent.self)
        for e in targets {
            if var s = w.MSL_get(MSL_StateComponent.self, for: e) {
                s.isHinted = on
                w.MSL_set(s, on: e)
            }
        }
        return w
    }

    // MARK: - 状态写入小工具

    private static func MSL_setSelected(_ value: Bool, on e: MSL_Entity, in w: inout MSL_World) {
        if var s = w.MSL_get(MSL_StateComponent.self, for: e) { s.isSelected = value; w.MSL_set(s, on: e) }
    }
    private static func MSL_setRemoved(on e: MSL_Entity, in w: inout MSL_World) {
        if var s = w.MSL_get(MSL_StateComponent.self, for: e) {
            s.isRemoved = true; s.isSelected = false; s.isHinted = false
            w.MSL_set(s, on: e)
        }
    }
}
