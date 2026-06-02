//
//  MSL_ECS.swift
//  Mahjong Solitaire: Dragon's Match
//
//  轻量 Entity-Component-System 框架。这是本项目区别于以往所有项目的架构核心：
//  数据（Component）与实体（Entity）分离，逻辑（System）以纯函数操作 World。
//
//  Entity = 一个唯一 ID；Component = 贴在实体上的数据；World = 组件仓库 + 查询。
//

import Foundation

/// 实体：仅是一个稳定的唯一标识。
struct MSL_Entity: Hashable, Codable {
    let id: Int
}

/// 组件标记协议。所有组件均为值类型（struct），保证状态快照可复制（供回溯）。
protocol MSL_Component {}

/// 组件世界。按组件类型分桶存储 [EntityID: Component]，提供增删查与查询。
///
/// 设计为值语义（struct）：整体可被廉价复制，用于「时间回溯」的状态快照。
struct MSL_World {

    private var nextID: Int = 0
    /// 类型擦除存储：组件类型名 → (实体ID → 组件)。
    private var stores: [String: [Int: MSL_Component]] = [:]
    /// 现存实体集合。
    private(set) var entities: Set<Int> = []

    // MARK: - 实体生命周期

    mutating func MSL_createEntity() -> MSL_Entity {
        let e = MSL_Entity(id: nextID)
        nextID += 1
        entities.insert(e.id)
        return e
    }

    mutating func MSL_destroy(_ entity: MSL_Entity) {
        entities.remove(entity.id)
        for key in stores.keys {
            stores[key]?.removeValue(forKey: entity.id)
        }
    }

    // MARK: - 组件增删查

    mutating func MSL_set<C: MSL_Component>(_ component: C, on entity: MSL_Entity) {
        let key = String(describing: C.self)
        stores[key, default: [:]][entity.id] = component
    }

    func MSL_get<C: MSL_Component>(_ type: C.Type, for entity: MSL_Entity) -> C? {
        let key = String(describing: C.self)
        return stores[key]?[entity.id] as? C
    }

    mutating func MSL_remove<C: MSL_Component>(_ type: C.Type, from entity: MSL_Entity) {
        let key = String(describing: C.self)
        stores[key]?.removeValue(forKey: entity.id)
    }

    func MSL_has<C: MSL_Component>(_ type: C.Type, on entity: MSL_Entity) -> Bool {
        let key = String(describing: C.self)
        return stores[key]?[entity.id] != nil
    }

    // MARK: - 查询

    /// 返回拥有指定组件类型的所有实体（按 ID 升序，保证确定性）。
    func MSL_query<C: MSL_Component>(_ type: C.Type) -> [MSL_Entity] {
        let key = String(describing: C.self)
        guard let bucket = stores[key] else { return [] }
        return bucket.keys.sorted().map { MSL_Entity(id: $0) }
    }

    /// 返回 (实体, 组件) 对，便于遍历。
    func MSL_pairs<C: MSL_Component>(_ type: C.Type) -> [(MSL_Entity, C)] {
        let key = String(describing: C.self)
        guard let bucket = stores[key] else { return [] }
        return bucket.keys.sorted().compactMap { id in
            guard let c = bucket[id] as? C else { return nil }
            return (MSL_Entity(id: id), c)
        }
    }

    var MSL_entityCount: Int { entities.count }
}
