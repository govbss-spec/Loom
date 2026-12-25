import Foundation
import LoomBenchScenes
import LoomCore
let scenario = try Scenario.named(CommandLine.arguments[1])
var data = SeededData(seed: scenario.seed)
let state = scenario.state(&data)
let items = state["items"]!.asList!
precondition(items.count == 1500 && state.count == 1)
let rows = items.map { LoomJSON.encode($0)! }
print("{\"state\":{\"items\":[\(rows.joined(separator: ","))]}}")
