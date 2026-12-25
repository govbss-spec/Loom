import Foundation
import LoomCompiler
import LoomCore
import LoomNavigation
import LoomUI

let folder = URL(fileURLWithPath: ".build/LoomDesktop/Loom_LoomBenchScenes.resources/Scenarios", isDirectory: true)
let source = folder.appendingPathComponent("sticker-grid-fling.loom")
func text(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }
let document = try LoomCompiler.compile(try text(source), modules: { path, _ in
    let module = folder.appendingPathComponent(URL(fileURLWithPath: path).lastPathComponent)
    return LoomModuleSource(id: module.path, text: try text(module))
}, sourceID: source.path)
let data = try Data(contentsOf: URL(fileURLWithPath: "stickers.json"))
guard case let .record(wrapper)? = LoomJSON.decodeUTF8(data, maxBytes: 64 << 20, maxNodes: 2_000_000, maxDepth: 48),
      case let .record(state)? = wrapper["state"], case let .list(items)? = state["items"] else { fatalError() }
let ids = try text(URL(fileURLWithPath: "initial-ids.txt")).split(separator: "\n").map { Int($0)! }
precondition(items.count == 1500 && ids.count == 70 && Set(ids).count == ids.count)
let window = LoomViewWindow(size: CGSize(width: 520, height: 1360))
let view = LoomView(document: document, initialState: ["items": .list(items)], frame: window.root.bounds,
                    layers: { _ in LoomHostedArtwork(playsMedia: false) }, trust: .app)
window.root.addSubview(view)
let tiles = view.elements(where: { $0.kind == .media }, limit: .max)
func rowID(_ tile: Element) -> Int {
    var current: Element? = tile
    while let node = current {
        if case let .int(id) = node.key { return id }
        current = node.parent
    }
    fatalError("no ancestor key")
}
let mounted = tiles.map(rowID)
precondition(tiles.count == 100)
for (id,tile) in zip(mounted,tiles) {
    guard case let .record(row) = items[id] else { fatalError() }
    precondition(row["id"]?.asInt == id && row["header"] == .bool(false))
    precondition(tile.style.image == "sticker:\(row["hue"]!.asInt!)")
}
precondition(mounted.starts(with: ids))
let byID = Dictionary(uniqueKeysWithValues: zip(mounted,tiles))
let probes = ids.map { byID[$0]! }

@inline(never) func sweep(_ view: LoomView, _ sample: [Element]) -> Int {
    var hits = 0
    for element in sample where view.hostsContent(of: element) { hits += 1 }
    return hits
}

let repeats = 128
var batches: [(Int, UInt64, Int)] = []
batches.reserveCapacity(60)
for i in -10..<60 {
    var hits = 0
    let t = DispatchTime.now().uptimeNanoseconds
    for _ in 0..<repeats { hits += sweep(view,probes) }
    let ns = DispatchTime.now().uptimeNanoseconds - t
    precondition(hits == repeats * probes.count)
    if i >= 0 { batches.append((i,ns,hits)) }
}
for e in tiles { precondition(view.hostsContent(of: e)) }
for (i,ns,hits) in batches { print(i,ns,hits,tiles.count,separator:",") }
view.removeFromSuperview()
