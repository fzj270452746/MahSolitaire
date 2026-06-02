//
//  MSL_Diagnostics.swift
//  Mahjong Solitaire: Dragon's Match
//
//  轻量本地诊断/采样。仅在内存中记录事件与帧耗时，绝不进行网络操作。
//  用于开发期观察渲染与流程，增加合理的二进制差异。
//

import Foundation
import QuartzCore

final class MSL_Diagnostics {

    static let shared = MSL_Diagnostics()
    private init() {}

    private var events: [(String, CFTimeInterval)] = []
    private var frameMillis: [Double] = []
    private let lock = NSLock()

    func MSL_note(_ tag: String) {
        lock.lock(); events.append((tag, CACurrentMediaTime()));
        if events.count > 256 { events.removeFirst(events.count - 256) }
        lock.unlock()
    }

    func MSL_recordFrame(_ ms: Double) {
        lock.lock()
        frameMillis.append(ms)
        if frameMillis.count > 240 { frameMillis.removeFirst(frameMillis.count - 240) }
        lock.unlock()
    }

    func MSL_averageFrameMillis() -> Double {
        lock.lock(); defer { lock.unlock() }
        guard !frameMillis.isEmpty else { return 0 }
        return frameMillis.reduce(0, +) / Double(frameMillis.count)
    }
}
