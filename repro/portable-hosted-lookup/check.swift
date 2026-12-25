import Foundation
import LoomCore
import LoomCompiler
import LoomUI
import LoomNavigation

var state: UInt64 = 76543123
func random(_ modulus: Int) -> Int {
    state = state &* 6364136223846793005 &+ 1442695040888963407
    return Int(state >> 32) % modulus
}

let document = try LoomCompiler.compile("""
state names = []
VStack(spacing: 0) {
    for row in names key row { Media(row).frame(width: 6, height: 1).id(row) }
}
""")
let win = LoomViewWindow(size: CGSize(width: 90, height: 250))
let layers = (0..<150).map { _ in LoomHostedArtwork() }
var allow = Set<Int>()
var native = Set<Int>()
func makeView() -> LoomView {
    let view = LoomView(document: document, frame: win.root.bounds, media: { e, _ in
        native.contains(Int(e.style.image)!) ? LoomViewSlot(LoomHostView(frame: .zero)) : nil
    }, layers: { e in
        let n = Int(e.style.image)!
        return n % 11 == 3 ? nil : layers[n]
    }, trust: .app)
    view.hostedLayerFilter = { allow.contains(Int($0.style.image)!) }
    win.root.addSubview(view)
    return view
}
let views = [makeView(),makeView()]
var old = [[Element](),[Element]()]
var total = 0
var trueCount = 0
var signature: UInt64 = 0
let counts = [0,1,2,8,15,16,17,18,23,57,64,80,100,128]
for i in 0..<1200 {
    let j = random(2), view = views[j]
    var rows = Array(0..<150)
    for k in rows.indices.dropFirst().reversed() { rows.swapAt(k,random(k+1)) }
    rows = Array(rows.prefix(counts[random(counts.count)]))
    allow = Set(rows.filter { _ in random(5) != 0 })
    native = Set(rows.filter { _ in random(2) == 0 })
    view.runtime.set("names",.list(rows.map { .string(String($0)) }))
    view.updateNow()
    if i % 9 == 0 { view.hostedLayerFilter = { allow.contains(Int($0.style.image)!) } }
    let current = views.map { $0.elements(where: { $0.kind == .media }, limit: .max) }
    precondition(current[j].count == rows.count)
    for k in 0..<2 {
        let v = views[k]
        let active = Set(current[k].map(ObjectIdentifier.init))
        var probes = current[k] + old[k] + current[1-k].prefix(5)
        for index in probes.indices.dropFirst().reversed() { probes.swapAt(index,random(index+1)) }
        for e in probes + current[k] {
            let has = v.hostsContent(of:e)
            if !active.contains(ObjectIdentifier(e)) { precondition(!has) }
            if v.nativeView(for:e) != nil { precondition(has) }
            total += 1
            if has { trueCount += 1 }
            signature = signature &* 31 &+ (has ? 1 : 0)
        }
    }
    old = current
}
print(total, trueCount, signature)
