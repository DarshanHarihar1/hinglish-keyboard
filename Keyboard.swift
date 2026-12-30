// Modified from the original Apache 2.0 version; see LICENSE.
import UIKit

final class Keyboard: UIInputViewController {
  let mic = UIButton(configuration: .plain())
  private var problem = "", problemUntil = Date.distantPast
  var timer: Timer?
  var id = "", waiting = false
  var doc: UUID?
  var retryUntil = Date.distantPast
  var since = Date(), lastPulse = Date.distantPast
  private var draft = ""
  private var staleSince: Date?
  private var lastState: Packet?
  private var leading = "", shown = ""
  var buttons = [UIButton]()
  override func viewDidLoad() {
    super.viewDidLoad()
    let stack = UIStackView()
    stack.axis = .vertical
    stack.spacing = 7
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    let height = view.heightAnchor.constraint(equalToConstant: 270)
    height.priority = .defaultHigh
    NSLayoutConstraint.activate([
      height, stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 7),
      stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -7),
      stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 5),
      stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -5),
    ])
    mic.addTarget(self, action: #selector(toggle), for: .touchUpInside)
    mic.heightAnchor.constraint(equalToConstant: 48).isActive = true
    stack.addArrangedSubview(mic)
    for keys in ["qwertyuiop", "asdfghjkl", "zxcvbnm⌫", "🌐, .⏎"] {
      let row = UIStackView()
      row.spacing = 6
      row.distribution = keys.contains(" ") ? .fill : .fillEqually
      if keys.hasPrefix("a") {
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = .init(top: 0, leading: 18, bottom: 0, trailing: 18)
      }
      stack.addArrangedSubview(row)
      row.heightAnchor.constraint(equalToConstant: 43).isActive = true
      for ch in keys {
        let b = UIButton(type: .system)
        b.backgroundColor = Self.key
        b.tintColor = .label
        b.layer.cornerRadius = 8
        b.layer.shadowOpacity = 0.25
        b.layer.shadowRadius = 0
        b.layer.shadowOffset = CGSize(width: 0, height: 1)
        b.titleLabel?.font = .systemFont(ofSize: ch == " " ? 16 : 22)
        if keys.contains(" "), ch != " " {
          b.widthAnchor.constraint(equalToConstant: ch == "⏎" ? 72 : 46).isActive = true
        }
        let symbols: [Character: (String, String)] = [
          "🌐": ("globe", "Next keyboard"), "⌫": ("delete.left", "Delete"),
          "⏎": ("return", "Return"),
        ]
        if let (image, label) = symbols[ch] {
          b.setImage(UIImage(systemName: image), for: .normal)
          b.accessibilityLabel = label
        } else {
          b.setTitle(ch == " " ? "space" : String(ch), for: .normal)
        }
        if ch == "🌐" {
          b.addTarget(
            self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        } else {
          buttons.append(b)
          b.addAction(
            UIAction { [weak self] _ in
              guard let self else { return }
              if ch == "⌫" {
                self.textDocumentProxy.deleteBackward()
              } else {
                self.textDocumentProxy.insertText(ch == "⏎" ? "\n" : String(ch))
              }
            }, for: .touchUpInside)
        }
        row.addArrangedSubview(b)
      }
    }
  }

  static let key = UIColor {
    $0.userInterfaceStyle == .dark ? UIColor(white: 0.42, alpha: 1) : .white
  }
  static let rani = UIColor(red: 0.76, green: 0.09, blue: 0.36, alpha: 1)
  static let marigold = UIColor(red: 1, green: 0.76, blue: 0.2, alpha: 1)
  static let ink = UIColor(red: 0.17, green: 0.03, blue: 0.1, alpha: 1)

  // One wide bar: what is happening, and the button for it.
  private func show(_ text: String, live: Bool, ready: Bool) {
    let look = "\(text)|\(live)|\(ready)|\(waiting)"
    guard look != shown else { return }
    shown = look
    var c = UIButton.Configuration.plain()
    c.background.backgroundColor = live ? Self.rani : ready ? Self.marigold : .systemGray4
    c.background.cornerRadius = 24
    let color: UIColor = live ? .white : ready ? Self.ink : .label
    c.baseForegroundColor = color
    c.title = text
    // Set here so the text stays readable while the bar is disabled.
    c.titleTextAttributesTransformer = .init { _ in
      var a = AttributeContainer()
      a.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
      a.foregroundColor = color
      return a
    }
    c.imageColorTransformer = .init { _ in color }
    c.titleLineBreakMode = .byTruncatingHead
    c.image = UIImage(systemName: live ? "stop.fill" : ready ? "mic.fill" : "mic.slash.fill")
    c.imagePadding = 8
    c.showsActivityIndicator = waiting
    mic.configuration = c
    mic.accessibilityLabel = live ? "Stop and insert" : "Dictate"
    mic.accessibilityValue = text
  }
  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
      self?.refresh()
    }
    refresh()
  }
  override func viewWillDisappear(_ animated: Bool) {
    timer?.invalidate()
    cancel()
    super.viewWillDisappear(animated)
  }

  // The Hinglish draft shows above the keys only. The text field gets the finished message.
  private func finish(_ value: String) {
    guard doc == textDocumentProxy.documentIdentifier else { return }
    if !value.isEmpty { textDocumentProxy.insertText(leading + value) }
    draft = ""
  }
  func cancel() {
    draft = ""
    if !id.isEmpty { Box.put("cmd", Packet(id, "cancel")) }
    id = ""
    waiting = false
    doc = nil
  }
  @objc func toggle() {
    if waiting { return }
    if id.isEmpty {
      guard let session = Box.get("state"), session.fresh(5), session.id.isEmpty else {
        refresh()
        return
      }
      retryUntil = .distantPast
      id = UUID().uuidString
      doc = textDocumentProxy.documentIdentifier
      leading = ""
      if (textDocumentProxy.selectedText ?? "").isEmpty,
        let last = textDocumentProxy.documentContextBeforeInput?.last,
        last.isLetter || last.isNumber || ".!?".contains(last)
      {
        leading = " "
      }
      Box.put("pulse", Packet(id, "active"))
      Box.put("cmd", Packet(id, "start"))
    } else {
      waiting = true
      Box.put("cmd", Packet(id, "stop"))
    }
    since = Date()
    refresh()
  }

  func refresh() {
    if let s = Box.get("state") { lastState = s }
    let state = lastState
    let paused = state?.id == "paused"
    let ready = !paused && state?.fresh(5) == true
    if ready { staleSince = nil } else if staleSince == nil { staleSince = Date() }
    if !id.isEmpty {
      if doc != textDocumentProxy.documentIdentifier || !ready {
        cancel()
      } else if waiting, let result = Box.get("result"), result.id == id, result.fresh(12) {
        Box.clear("result")
        finish(result.value)
        if let note = result.note {
          problem = note + ". Inserted the original"
          problemUntil = Date().addingTimeInterval(6)
        }
        id = ""
        waiting = false
        doc = nil
        if result.value.isEmpty {
          retryUntil = Date().addingTimeInterval(4)
        }
      } else if (waiting || state?.id != id) && Date().timeIntervalSince(since) > (waiting ? 30 : 10) {
        cancel()
      } else if Date().timeIntervalSince(lastPulse) > 0.75 {
        Box.put("pulse", Packet(id, "active"))
        lastPulse = Date()
      }
    }
    let live = !id.isEmpty
    if live, let partial = Box.get("preview"), partial.id == id, partial.fresh(12) {
      draft = partial.value
    }
    buttons.forEach { $0.isEnabled = !live }
    mic.isEnabled = ready && !waiting && (live || state?.id == "")
    let text: String
    if !ready {
      if !hasFullAccess {
        text = "Turn on Full Access in Settings"  // without it iOS hides the app's state
      } else if paused {
        text = "Paused. Resume in the app"
      } else if let staleSince, Date().timeIntervalSince(staleSince) < 1.5 {
        text = "Connecting…"
      } else {
        text = "Open the app to start the mic"
      }
    } else if waiting {
      text = "Writing…"
    } else if live {
      text = !draft.isEmpty ? draft : (state?.id == id ? "Listening…" : "Starting…")
    } else if Date() < problemUntil {
      text = problem
    } else if Date() < retryUntil {
      text = "Didn't hear anything. Tap to retry"
    } else {
      text = "Tap and speak"
    }
    show(text, live: live, ready: ready)
  }
}
