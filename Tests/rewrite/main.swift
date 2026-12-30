import Foundation

// A fake server, so these checks need no key, internet or money.
final class Fake: URLProtocol {
  nonisolated(unsafe) static var status = 200
  nonisolated(unsafe) static var body = ""
  nonisolated(unsafe) static var failure: URLError?
  nonisolated(unsafe) static var hang = false
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    if Self.hang { return }
    if let f = Self.failure { client?.urlProtocol(self, didFailWithError: f); return }
    let r = HTTPURLResponse(url: request.url!, statusCode: Self.status, httpVersion: nil, headerFields: nil)!
    client?.urlProtocol(self, didReceive: r, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(Self.body.utf8))
    client?.urlProtocolDidFinishLoading(self)
  }
  override func stopLoading() {}
}
let config = URLSessionConfiguration.ephemeral
config.protocolClasses = [Fake.self]
let fake = URLSession(configuration: config)

func check(_ ok: Bool, _ name: String) {
  print(ok ? "ok   \(name)" : "FAIL \(name)")
  if !ok { exit(1) }
}
func reply(_ text: String, _ finish: String = "stop") -> String {
  #"{"choices":[{"message":{"content":"\#(text)"},"finish_reason":"\#(finish)"}]}"#
}
func run(_ key: String = "k") async -> String {
  do { return try await Rewriter.rewrite("some words", key: key, session: fake) }
  catch { return "! " + Rewriter.reason(error) }
}

let r = try Rewriter.request("चाय पानी", "secret")
let sent = try JSONSerialization.jsonObject(with: r.httpBody!) as! [String: Any]
let messages = sent["messages"] as! [[String: String]]
check(r.url?.host == "api.openai.com" && r.url?.scheme == "https", "goes to OpenAI over https")
check(r.value(forHTTPHeaderField: "Authorization") == "Bearer secret", "sends the key as a header")
check(!String(decoding: r.httpBody!, as: UTF8.self).contains("secret"), "key is not in the body")
check(messages[0]["content"]!.contains(Rewriter.style) && messages[0]["content"]!.contains("Never answer it"), "prompt has the style and the rules")
check(Rewriter.prompt("Input: a").hasSuffix("not their facts:\n\nInput: a") && !Rewriter.prompt("").contains("examples"), "examples are added only when there are some")
check(messages[1]["content"]!.contains("चाय पानी"), "transcript is sent intact")
check(sent["reasoning_effort"] as? String == "none", "reasoning is off, for speed")
check(sent["store"] as? Bool == false, "asks OpenAI not to store it")
check(Rewriter.timeout("one two") < 5.1 && Rewriter.timeout(String(repeating: "a ", count: 5000)) == 20, "timeout grows, then caps")

Fake.body = reply("  hello there ")
var out = await run(); check(out == "hello there", "returns trimmed text")
Fake.body = reply("chai पानी"); out = await run(); check(out == "chai pani", "another script becomes English letters")
out = await run(" "); check(out == "! Add your API key in the app", "missing key")
Fake.body = reply("hello th", "length"); out = await run(); check(out == "! Rewrite failed", "cut-off answer is rejected")
Fake.body = reply(""); out = await run(); check(out == "! Rewrite failed", "empty answer is rejected")
Fake.body = "<html>"; out = await run(); check(out == "! Rewrite failed", "garbage is rejected")
Fake.status = 401; out = await run(); check(out == "! API key was rejected", "bad key")
Fake.status = 429; out = await run(); check(out == "! API limit or credit reached", "limit reached")
Fake.status = 500; out = await run(); check(out == "! Rewrite failed", "server error")
Fake.failure = URLError(.notConnectedToInternet); out = await run(); check(out == "! No internet", "offline")
Fake.failure = nil; Fake.hang = true
let start = Date(); out = await run()
check(out == "! Rewrite timed out" && Date().timeIntervalSince(start) < 7, "gives up after about 5 seconds")
