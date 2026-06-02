//
//  MSL_Components.swift
//  Mahjong Solitaire: Dragon's Match
//
//  贴在牌实体上的 ECS 组件。全部为 struct（值类型），整个 World 可被廉价快照，
//  供「时间回溯」复制状态。渲染节点的引用单独放在 GameViewController 的映射表，
//  不进 World，以保持 World 可复制/可比较。
//

import Foundation

/// 牌在牌塔中的栅格坐标。坐标系采用「半格」单位：每张牌占 2×2 半格，
/// 故相邻牌的 x/y 相差 2；上层可半格错位（相差 1）以呈现经典叠放。
struct MSL_GridComponent: MSL_Component, Hashable {
    var layer: Int   // z，越大越靠上
    var x: Int       // 半格列（footprint 覆盖 x...x+1）
    var y: Int       // 半格行（footprint 覆盖 y...y+1）
}

/// 牌的种类（决定配对与显示）。
struct MSL_KindComponent: MSL_Component {
    var kind: MSL_TileKind
}

/// 牌的运行时状态。
struct MSL_StateComponent: MSL_Component {
    var isRemoved: Bool = false     // 已消除
    var isSelected: Bool = false    // 当前被选中（待配对）
    var isHinted: Bool = false      // 龙息高亮中
}
