import Foundation
import LoomCompiler
import LoomCore
import LoomNavigation
import LoomUI
import ProbeMalloc

let n = Int(CommandLine.arguments[1])!
let count = Int(CommandLine.arguments[2])!
precondition([16, 17, 128, 1024].contains(n) && count > 0)
let document = try LoomCompiler.compile("""
state rows = []
VStack(spacing: 0) {
    for row in rows key row { Media(row).frame(width: 20, height: 1).id(row) }
}
""")
let window = LoomViewWindow(size: CGSize(width: 200, height: 1024))
let rows: [Value] = (0..<n).map { .string(String($0)) }

struct Grid {
    let view: LoomView
    let elements: [Element]
    let shuffled: [Element]

    init() {
        let v = LoomView(document: document, initialState: ["rows": .list(rows)], frame: window.root.bounds,
                         layers: { _ in LoomHostedArtwork(playsMedia: false) }, trust: .app)
        window.root.addSubview(v)
        let tiles = v.elements(where: { $0.kind == .media }, limit: .max)
        precondition(tiles.count == n)
        for i in tiles.indices { precondition(tiles[i].style.image == String(i)) }
        view = v
        elements = tiles
        shuffled = tiles.indices.map { tiles[($0 * 149 + 37) % tiles.count] }
    }

    @inline(never) func scan(_ probes: [Element]) -> Int {
        var hits = 0
        for tile in probes where view.hostsContent(of: tile) { hits += 1 }
        precondition(hits == n)
        return hits
    }

    @inline(never) func reset() {
        let last = elements[n - 1]
        view.hostedLayerFilter = { $0 !== last }
        precondition(!view.hostsContent(of: last))
        view.hostedLayerFilter = nil
    }
}

@inline(never) func sample(_ grids: [Grid]) -> [(ProbeBytes, Int)] {
    let expected = grids.count * n
    var results = [(ProbeBytes, Int)]()
    results.reserveCapacity(12)
    func record(_ hits: Int) { results.append((retained_bytes(), hits)) }
    func sweep(_ shuffled: Bool) {
        var hits = 0
        for g in grids { hits += g.scan(shuffled ? g.shuffled : g.elements) }
        precondition(hits == expected)
        record(hits)
    }
    func reset() {
        for g in grids { g.reset() }
        record(0)
    }
    record(0)
    sweep(false)
    var hits = 0
    for g in grids where g.view.hostsContent(of: g.elements[n/2]) { hits += 1 }
    precondition(hits == grids.count)
    record(hits)
    sweep(true)
    sweep(true)
    reset()
    sweep(false)
    sweep(true)
    reset()
    sweep(false)
    return results
}

@inline(never) func warmup() {
    let g = Grid()
    _ = sample([g])
    g.view.removeFromSuperview()
}
warmup()
let grids = (0..<count).map { _ in Grid() }
for g in grids { g.reset() }
let results = sample(grids)
let stages = ["populated", "ordered", "first_mismatch", "scrambled", "repeat", "reset", "reordered", "rebuilt", "reset_again", "finished"]
precondition(results.count == stages.count)
for i in stages.indices {
    let (bytes, hits) = results[i]
    print(stages[i], bytes.in_heap, bytes.mapped, hits, separator: ",")
}
for g in grids { g.view.removeFromSuperview() }
