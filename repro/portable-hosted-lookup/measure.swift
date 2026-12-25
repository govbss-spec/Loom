import Foundation
import LoomCompiler
import LoomCore
import LoomUI
import LoomNavigation

let source = """
state rows = []
VStack(spacing: 0) {
    for row in rows key row { Media(row).frame(width: 20, height: 1).id(row) }
}
"""
let document = try LoomCompiler.compile(source)
let window = LoomViewWindow(size: CGSize(width: 200, height: 1024))

@inline(never) func make(_ count: Int, _ mode: String) -> (LoomView, [Element]) {
    let rows: [Value] = (0..<count).map { .string(String($0)) }
    let view = LoomView(document: document, initialState: ["rows": .list(rows)], frame: window.root.bounds,
                        layers: { _ in LoomHostedArtwork(playsMedia: false) }, trust: .app)
    window.root.addSubview(view)
    if mode == "half" || mode == "native" {
        if mode == "native" { view.media = { _,_ in LoomViewSlot(LoomHostView(frame: .zero)) } }
        view.hostedLayerFilter = { Int($0.style.image)! % 2 == 0 }
    }
    let all = view.elements(where: { $0.kind == .media }, limit: .max)
    precondition(all.count == count)
    let sample: [Element]
    switch mode {
    case "scrambled": sample = (0..<count).map { all[($0 * 149 + 37) % count] }
    case "slice": sample = Array(all.suffix(64))
    default: sample = all
    }
    return (view, sample)
}

@inline(never) func scan(_ view: LoomView, _ sample: [Element], _ updates: Bool, _ loops: Int) -> Int {
    var hits = 0
    for _ in 0..<loops {
        if updates { view.updateNow() }
        for e in sample { if view.hostsContent(of: e) { hits &+= 1 } }
    }
    return hits
}

func timed(_ count: Int, _ mode: String, _ updates: Bool) {
    let (view, sample) = make(count, mode)
    defer { view.removeFromSuperview() }
    let expected = mode == "half" ? count / 2 : sample.count
    let loops = updates ? max(1,1024/count) : max(2,8192/sample.count)
    for i in -10..<60 {
        let start = DispatchTime.now().uptimeNanoseconds
        let hits = scan(view, sample, updates, loops)
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        precondition(hits == expected * loops)
        if i >= 0 { print(updates ? "update" : "query", mode, count, i, Double(elapsed) / Double(loops) / 1000, hits) }
    }
}

for n in [8, 32, 128, 512, 1024] {
    timed(n, "ordered", false)
    timed(n, "ordered", true)
    if n >= 128 {
        for mode in ["scrambled", "slice", "half", "native"] {
            timed(n, mode, false)
            timed(n, mode, true)
        }
    }
}

func sliding(_ n: Int, _ visible: Int, _ scrambled: Bool) {
    let (view, original) = make(n, "ordered")
    defer { view.removeFromSuperview() }
    var probes = original
    var total = 0
    for i in 0..<70 {
        let next = (i + 1..<(n + i + 1)).map { Value.string(String($0)) }
        let index = (n - visible) / 2
        probes = Array(original[(index + i + 1)..<(index + i + 1 + visible)])
        if scrambled {
            let items = probes
            probes = (0..<visible).map { items[($0 * 149 + 37) % visible] }
        }
        let start = DispatchTime.now().uptimeNanoseconds
        view.runtime.set("rows", .list(next))
        view.updateNow()
        let arranged = DispatchTime.now().uptimeNanoseconds
        let hits = scan(view, probes, false, 1)
        let end = DispatchTime.now().uptimeNanoseconds
        precondition(hits == visible)
        total += hits
        if i >= 10 {
            let name = scrambled ? "shuffled" : "visible"
            print("churn", name + String(visible), n, i - 10, Double(end - start)/1000, hits)
            print("cold", name + String(visible), n, i - 10, Double(end - arranged)/1000, hits)
        }
    }
    precondition(total == 70 * visible)
}
sliding(1024, 1, false)
sliding(1024, 64, false)
sliding(1024, 128, true)
