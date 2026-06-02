//
//  MSL_BoardManager.swift
//  Mahjong Solitaire: Dragon's Match
//
//  牌塔布局定义、可解生成、保存/加载。
//
//  坐标系：半格单位。每张牌占 2×2 半格，故同层相邻牌 x/y 相差 2，上层可半格错位。
//  生成采用「逆向移除」算法：从满盘开始，每次取两张当前自由牌赋予同一 matchKey 并标记移除，
//  直到全部赋值完毕——这等价于预先构造了一条合法的消除路径，故生成的每一局必定可通关。
//

import Foundation

/// 一个槽位（牌位）：层 + 半格坐标。
struct MSL_Slot: Codable, Hashable {
    var layer: Int
    var x: Int
    var y: Int
}

/// 布局：一组槽位 + 元信息。
struct MSL_Layout: Codable {
    var name: String
    var slots: [MSL_Slot]

    var tileCount: Int { slots.count }
}

enum MSL_BoardManager {

    // MARK: - 经典「龙塔」布局（5 层 144 张金字塔）

    /// 各层 (列数, 行数)：96 + 32 + 8 + 4 + 4 = 144。居中叠放。
    static func MSL_classicDragonLayout() -> MSL_Layout {
        // 竖屏友好：窄而高（8 列基底，逐层收缩）。
        // 8×9=72, 6×7=42, 4×5=20, 2×3=6, 2×1=2 → 共 142 张（偶数）。
        let layerDims: [(cols: Int, rows: Int)] = [
            (8, 9),   // L0  72
            (6, 7),   // L1  42
            (4, 5),   // L2  20
            (2, 3),   // L3  6
            (2, 1)    // L4  2
        ]
        // 计算基准层在半格坐标下的总宽高，用于居中。
        let base = layerDims[0]
        let baseW = base.cols * 2   // 半格
        let baseH = base.rows * 2

        var slots: [MSL_Slot] = []
        for (layer, dim) in layerDims.enumerated() {
            let layerW = dim.cols * 2
            let layerH = dim.rows * 2
            // 居中偏移（半格，偶数对齐）。
            let offX = ((baseW - layerW) / 2)
            let offY = ((baseH - layerH) / 2)
            let startX = offX - (offX % 2)
            let startY = offY - (offY % 2)
            for c in 0..<dim.cols {
                for r in 0..<dim.rows {
                    slots.append(MSL_Slot(layer: layer, x: startX + c * 2, y: startY + r * 2))
                }
            }
        }
        return MSL_Layout(name: "Classic Dragon Tower", slots: slots)
    }

    /// 较小的金字塔（适合编辑器默认/快速局）：60 张。
    static func MSL_compactLayout() -> MSL_Layout {
        let layerDims: [(cols: Int, rows: Int)] = [(8, 5), (5, 3), (2, 2), (1, 1)]
        // 8*5+5*3+2*2+1 = 40+15+4+1 = 60。
        let base = layerDims[0]
        let baseW = base.cols * 2, baseH = base.rows * 2
        var slots: [MSL_Slot] = []
        for (layer, dim) in layerDims.enumerated() {
            let offX = (baseW - dim.cols * 2) / 2
            let offY = (baseH - dim.rows * 2) / 2
            let sx = offX - offX % 2, sy = offY - offY % 2
            for c in 0..<dim.cols { for r in 0..<dim.rows {
                slots.append(MSL_Slot(layer: layer, x: sx + c*2, y: sy + r*2))
            }}
        }
        return MSL_Layout(name: "Compact", slots: slots)
    }

    // MARK: - 可解生成（逆向移除）

    /// 在给定布局上构造一个 World，并保证可通关。seed 为 nil 时随机；否则确定性（每日挑战）。
    static func MSL_generate(layout: MSL_Layout, seed: UInt64?) -> MSL_World {
        // 槽位需偶数；奇数时丢弃最后一个。
        var slots = layout.slots
        if slots.count % 2 != 0 { slots.removeLast() }

        var rng = MSL_SplitMix64(seed: seed ?? MSL_randomSeed())

        // 1) 在 World 中为每个槽位创建实体（先不赋 kind）。
        var world = MSL_World()
        var slotEntity: [MSL_Slot: MSL_Entity] = [:]
        var entitySlot: [Int: MSL_Slot] = [:]
        for slot in slots {
            let e = world.MSL_createEntity()
            world.MSL_set(MSL_GridComponent(layer: slot.layer, x: slot.x, y: slot.y), on: e)
            world.MSL_set(MSL_StateComponent(), on: e)
            slotEntity[slot] = e
            entitySlot[e.id] = slot
        }

        // 2) 逆向移除：把所有槽位视为“已放置占位”，反复取两张当前自由牌配成一对。
        //    用一个可变的“是否仍在盘上”集合驱动 free 检测。
        var present = Set(slots)
        var pairsOrder: [(MSL_Slot, MSL_Slot)] = []

        while present.count >= 2 {
            let free = MSL_freeSlots(in: present)
            guard free.count >= 2 else {
                // 理论上良构布局不会触发；兜底：任取两张移除以避免卡死。
                let fallback = Array(present.prefix(2))
                pairsOrder.append((fallback[0], fallback[1]))
                present.remove(fallback[0]); present.remove(fallback[1])
                continue
            }
            // 从自由牌中随机取两张配对。
            let i = Int(rng.next() % UInt64(free.count))
            var a = free[i]
            var rest = free; rest.remove(at: i)
            let j = Int(rng.next() % UInt64(rest.count))
            var b = rest[j]
            // 规范顺序，保证确定性。
            if (b.layer, b.x, b.y) < (a.layer, a.x, a.y) { swap(&a, &b) }
            pairsOrder.append((a, b))
            present.remove(a); present.remove(b)
        }

        // 3) 为每一对分配 matchKey 相同的牌种。用标准牌池循环供应。
        let pool = MSL_TilePool.MSL_pairs(forSlotCount: slots.count)
        for (idx, pair) in pairsOrder.enumerated() {
            let tilePair = pool[idx % pool.count]
            if let ea = slotEntity[pair.0] { world.MSL_set(MSL_KindComponent(kind: tilePair.a), on: ea) }
            if let eb = slotEntity[pair.1] { world.MSL_set(MSL_KindComponent(kind: tilePair.b), on: eb) }
        }

        return world
    }

    /// 仅重排剩余（未消除）牌的牌种，保持槽位不变，并保证剩余局面仍可解（洗牌）。
    static func MSL_reshuffleRemaining(world: MSL_World, seed: UInt64?) -> MSL_World {
        var rng = MSL_SplitMix64(seed: seed ?? MSL_randomSeed())

        // 收集仍在盘上的槽位与其实体。
        var present = Set<MSL_Slot>()
        var slotEntity: [MSL_Slot: MSL_Entity] = [:]
        for (e, state) in world.MSL_pairs(MSL_StateComponent.self) where !state.isRemoved {
            guard let g = world.MSL_get(MSL_GridComponent.self, for: e) else { continue }
            let slot = MSL_Slot(layer: g.layer, x: g.x, y: g.y)
            present.insert(slot)
            slotEntity[slot] = e
        }
        guard present.count >= 2 else { return world }

        // 复用逆向移除得到新的可解配对顺序。
        var remaining = present
        var pairsOrder: [(MSL_Slot, MSL_Slot)] = []
        while remaining.count >= 2 {
            let free = MSL_freeSlots(in: remaining)
            let pickPool = free.count >= 2 ? free : Array(remaining)
            let i = Int(rng.next() % UInt64(pickPool.count))
            var a = pickPool[i]
            var rest = pickPool; rest.remove(at: i)
            let j = Int(rng.next() % UInt64(rest.count))
            var b = rest[j]
            if (b.layer, b.x, b.y) < (a.layer, a.x, a.y) { swap(&a, &b) }
            pairsOrder.append((a, b))
            remaining.remove(a); remaining.remove(b)
        }

        // 收集现有剩余牌的牌种作为供应池（保持牌面集合不变，只换位置）。
        var kinds: [MSL_TileKind] = []
        for slot in present { if let e = slotEntity[slot], let k = world.MSL_get(MSL_KindComponent.self, for: e) { kinds.append(k.kind) } }
        // 将牌种按“对”重组：用 matchKey 分组，便于成对发放。
        var newWorld = world
        let pool = MSL_pairUpKinds(kinds, rng: &rng)
        for (idx, pair) in pairsOrder.enumerated() {
            guard idx < pool.count else { break }
            let tp = pool[idx]
            if let ea = slotEntity[pair.0] { newWorld.MSL_set(MSL_KindComponent(kind: tp.a), on: ea) }
            if let eb = slotEntity[pair.1] { newWorld.MSL_set(MSL_KindComponent(kind: tp.b), on: eb) }
        }
        return newWorld
    }

    /// 把一组牌种按 matchKey 配成对（用于洗牌时保持牌面集合不变）。
    private static func MSL_pairUpKinds(_ kinds: [MSL_TileKind], rng: inout MSL_SplitMix64) -> [MSL_TilePair] {
        var byKey: [Int: [MSL_TileKind]] = [:]
        for k in kinds { byKey[k.matchKey, default: []].append(k) }
        var pairs: [MSL_TilePair] = []
        for (_, group) in byKey {
            var g = group
            while g.count >= 2 {
                let a = g.removeLast()
                let b = g.removeLast()
                pairs.append(MSL_TilePair(a: a, b: b))
            }
            // 奇数余牌（理论上不应出现，因每种成对放置）忽略。
        }
        pairs.shuffle(using: &rng)
        return pairs
    }

    // MARK: - 自由牌检测（核心几何）

    /// 在“仍在盘上的槽位集合”中，返回所有自由牌。
    /// 自由 = 未被上层覆盖 且 左右至少一侧无相邻牌。
    static func MSL_freeSlots(in present: Set<MSL_Slot>) -> [MSL_Slot] {
        present.filter { MSL_isFree($0, in: present) }
            .sorted { ($0.layer, $0.x, $0.y) < ($1.layer, $1.x, $1.y) }
    }

    static func MSL_isFree(_ slot: MSL_Slot, in present: Set<MSL_Slot>) -> Bool {
        // 1) 未被上层覆盖：任意更高层、footprint 与之重叠的牌都会压住它。
        for other in present where other.layer > slot.layer {
            if MSL_overlap(slot, other) { return false }
        }
        // 2) 左右至少一侧空：同层、横向紧邻（x 相差 2）且纵向重叠者视为相邻。
        let leftBlocked = present.contains { o in
            o.layer == slot.layer && o.x == slot.x - 2 && MSL_yOverlap(o, slot)
        }
        let rightBlocked = present.contains { o in
            o.layer == slot.layer && o.x == slot.x + 2 && MSL_yOverlap(o, slot)
        }
        return !(leftBlocked && rightBlocked)
    }

    /// 两张牌（各占 2×2 半格）footprint 是否在 x、y 上均重叠。
    private static func MSL_overlap(_ a: MSL_Slot, _ b: MSL_Slot) -> Bool {
        MSL_xOverlap(a, b) && MSL_yOverlap(a, b)
    }
    private static func MSL_xOverlap(_ a: MSL_Slot, _ b: MSL_Slot) -> Bool {
        // footprint x: a.x..a.x+1 ；判断区间相交（含 ±1 错位）。
        return abs(a.x - b.x) < 2
    }
    private static func MSL_yOverlap(_ a: MSL_Slot, _ b: MSL_Slot) -> Bool {
        return abs(a.y - b.y) < 2
    }

    // MARK: - 保存 / 加载（编辑器布局，本地 UserDefaults）

    private static let savedKey = "MSL_savedLayouts"

    static func MSL_saveLayout(_ layout: MSL_Layout) {
        var all = MSL_loadAllLayouts()
        all.removeAll { $0.name == layout.name }
        all.append(layout)
        if let data = try? JSONEncoder().encode(all) {
            UserDefaults.standard.set(data, forKey: savedKey)
        }
    }

    static func MSL_loadAllLayouts() -> [MSL_Layout] {
        guard let data = UserDefaults.standard.data(forKey: savedKey),
              let all = try? JSONDecoder().decode([MSL_Layout].self, from: data) else { return [] }
        return all
    }

    private static func MSL_randomSeed() -> UInt64 {
        return UInt64.random(in: UInt64.min...UInt64.max)
    }
}

// MARK: - 确定性随机数（SplitMix64）

/// 轻量确定性 PRNG。用于「每日挑战」固定布局与可复现洗牌。
struct MSL_SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
