import Foundation
import LoomCompiler
import LoomCore
import LoomNavigation
import LoomUI

let env = ProcessInfo.processInfo.environment
let counts = (env["LOOM_COUNTS"] ?? "8,16,32,128,512,1024").split(separator: ",").compactMap { Int($0) }
let samples = Int(env["LOOM_SAMPLES"] ?? "60")!
let warmups = Int(env["LOOM_WARMUP"] ?? "10")!
let scenarioFilter = env["LOOM_SCENARIOS"]?.split(separator: ",").map(String.init)
precondition(samples >= 5 && warmups >= 1 && counts.allSatisfy { $0 > 0 })

func percent(_ sorted: [Double], _ fraction: Double) -> Double {
    sorted[min(sorted.count - 1, max(0, Int(ceil(Double(sorted.count) * fraction)) - 1))]
}

func run(_ count: Int, half: Bool, scrambled: Bool, withUpdate: Bool, mode: String = "steady") throws {
    let key = "\(count)-\(half ? "half" : "all")-\(scrambled ? "scrambled" : "ordered")-\(withUpdate ? "update" : "lookup")-\(mode)"
    if let scenarioFilter, !scenarioFilter.contains(where: { key.contains($0) }) { return }
    let document = try LoomCompiler.compile("""
    VStack(spacing: 0) {
        for i in range(\(count)) key i { Media("tile\\(i)").frame(width: 20, height: 1) }
    }
    """)
    let window = LoomViewWindow(size: CGSize(width: 200, height: 1024))
    let view = LoomView(document: document, frame: window.root.bounds, layers: { _ in
        LoomHostedArtwork(playsMedia: false)
    }, trust: .app)
    window.root.addSubview(view)
    view.updateNow()
    let rows = view.elements(where: { $0.kind == .media }, limit: count + 1)
    precondition(rows.count == count, "rows \(rows.count) != \(count)")
    let even = Set(rows.enumerated().filter { $0.offset % 2 == 0 }.map { ObjectIdentifier($0.element) })
    let odd = Set(rows.enumerated().filter { $0.offset % 2 != 0 }.map { ObjectIdentifier($0.element) })
    if half { view.hostedLayerFilter = { even.contains(ObjectIdentifier($0)) } }
    view.updateNow()
    let probes = scrambled ? (0..<count).map { rows[(149 * $0 + 37) % count] } : rows
    let expectedHits = half ? (count + 1) / 2 : count
    let loops = mode == "steady" ? (withUpdate ? max(1, 1024 / count) : max(2, 8192 / count)) : max(1, 512 / count)
    var selectedEven = true
    func pass() -> Double {
        var hits = 0, expected = 0
        let start = DispatchTime.now().uptimeNanoseconds
        for _ in 0..<loops {
            if mode == "steady" {
                if withUpdate { view.updateNow() }
                for element in probes { if view.hostsContent(of: element) { hits += 1 } }
                expected += expectedHits
            } else {
                selectedEven.toggle()
                let kept = selectedEven ? even : odd
                view.hostedLayerFilter = { kept.contains(ObjectIdentifier($0)) }
                if withUpdate { view.updateNow() }
                if mode == "single" {
                    let middle = rows[count / 2]
                    if view.hostsContent(of: middle) { hits += 1 }
                    if kept.contains(ObjectIdentifier(middle)) { expected += 1 }
                } else {
                    for element in probes { if view.hostsContent(of: element) { hits += 1 } }
                    expected += kept.count
                }
            }
        }
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        precondition(hits == expected, "wrong hits \(hits) vs \(expected) in \(key)")
        return Double(elapsed) / Double(loops) / 1000
    }
    for _ in 0..<warmups { _ = pass() }
    var elapsed = [Double]()
    elapsed.reserveCapacity(samples)
    for _ in 0..<samples { elapsed.append(pass()) }
    let sorted = elapsed.sorted()
    let data = try JSONSerialization.data(withJSONObject: [
        "case": key, "rows": count, "loops": loops, "samples": elapsed, "p50_us": percent(sorted, 0.5),
        "p95_us": percent(sorted, 0.95), "hits": expectedHits
    ], options: [.sortedKeys])
    print(String(decoding: data, as: UTF8.self))
    view.removeFromSuperview()
}

for count in counts {
    for half in [false, true] {
        for scrambled in [false, true] {
            for withUpdate in [false, true] {
                try run(count, half: half, scrambled: scrambled, withUpdate: withUpdate)
            }
        }
    }
    if count >= 32 {
        try run(count, half: true, scrambled: false, withUpdate: false, mode: "single")
        try run(count, half: true, scrambled: true, withUpdate: true, mode: "churn")
    }
}
