import Foundation
// Uses the real API. Run through ./try.sh.
var words = Array(CommandLine.arguments.dropFirst())
if words.isEmpty { words = ["आज meeting कितने बजे है?"] }
let key = ProcessInfo.processInfo.environment["OPENAI_API_KEY"] ?? ""
for w in words {
  let start = Date()
  do {
    let out = try await Rewriter.rewrite(w, key: key)
    print("IN   \(w)\nOUT  \(out)\n     \(String(format: "%.2f", Date().timeIntervalSince(start))) s\n")
  } catch { print("IN   \(w)\nFAIL \(Rewriter.reason(error))\n") }
}
