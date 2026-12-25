import Foundation
import Glibc
import LoomCompiler
import LoomCore
import LoomNavigation
import LoomUI

let document = try LoomCompiler.compile("""
state rows = []
VStack(spacing: 0) {
    for row in rows key row { Media(row).frame(width: 20, height: 1).id(row) }
}
""")
let window = LoomViewWindow(size: CGSize(width: 200, height: 1024))
let seed = 0
let ordered = CommandLine.arguments[1] == "ordered"
let count = ordered ? 1024 : 128
let rows: [Value] = (0..<count).map { .string(String(seed + $0)) }
let view = LoomView(document: document, initialState: ["rows": .list(rows)], frame: window.root.bounds,
                    layers: { _ in LoomHostedArtwork(playsMedia: false) }, trust: .app)
window.root.addSubview(view)
if !ordered { view.hostedLayerFilter = { Int($0.style.image)! % 2 == 0 } }
let tiles = view.elements(where: { $0.kind == .media }, limit: .max)
precondition(tiles.count == count)
for i in tiles.indices { precondition(tiles[i].style.image == String(seed + i)) }

@inline(never) func lookup(_ view: LoomView, _ sample: [Element]) -> Int {
    var hits = 0
    for tile in sample where view.hostsContent(of: tile) { hits += 1 }
    return hits
}

func threadTime() -> Int {
    var t = timespec()
    precondition(clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t) == 0)
    return t.tv_sec * 1_000_000_000 + t.tv_nsec
}

struct Sample {
    let start: UInt64
    let updated: UInt64
    let end: UInt64
    let hits: Int
}
var samples = [Sample]()
var clocks = [(Int,Int)]()
samples.reserveCapacity(70 * 8)
clocks.reserveCapacity(70)
for _ in -10..<60 {
    let begin = threadTime()
    for _ in 0..<8 {
        let start = DispatchTime.now().uptimeNanoseconds
        if !ordered { view.updateNow() }
        let updated = DispatchTime.now().uptimeNanoseconds
        let hits = ordered ? lookup(view, tiles) : 0
        let end = DispatchTime.now().uptimeNanoseconds
        precondition(hits == (ordered ? 1024 : 0))
        samples.append(Sample(start: start, updated: updated, end: end, hits: hits))
    }
    clocks.append((begin,threadTime()))
}
for i in tiles.indices { precondition(view.hostsContent(of: tiles[i]) == (ordered || i % 2 == 0)) }
for j in 10..<70 {
    for i in 0..<8 {
        let x = samples[j * 8 + i]
        print(j-10, i, x.start, x.updated, x.end, x.hits, clocks[j].0, clocks[j].1, separator:",")
    }
}
view.removeFromSuperview()
