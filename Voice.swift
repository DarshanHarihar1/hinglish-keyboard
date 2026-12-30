// Modified from the original Apache 2.0 version; see LICENSE.
import AVFoundation
import SwiftUI

@main struct Voice: App {
  @StateObject private var mode = KeyboardMode()
  @AppStorage("language") private var lang = "hi"
  @AppStorage("micPaused") private var paused = false
  @Environment(\.scenePhase) private var phase
  @State private var clearing = false
  @State private var copied = false
  @State private var settings = false

  @MainActor private func connect() async {
    guard !paused, UIApplication.shared.applicationState == .active else { return }
    await mode.begin(lang)
  }

  private var status: String {
    if mode.recording { return "Listening. Tap to stop." }
    if mode.finishing { return "Writing it your way…" }
    if mode.ready { return "Tap the mic here, or on your keyboard." }
    if paused { return "The mic is paused. Tap to turn it on." }
    return mode.note.isEmpty ? "The mic is off. Tap to turn it on." : mode.note
  }

  var body: some Scene {
    WindowGroup {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 4) {
          Spacer()
          if mode.active {
            Button("Pause mic", systemImage: "pause.fill") {
              paused = true
              mode.disable()
            }.disabled(mode.recording || mode.finishing)
          }
          Button("Settings", systemImage: "gearshape.fill") { settings = true }
        }.labelStyle(.iconOnly).font(.title3).buttonStyle(Tap())
        StretchWord(
          stem: mode.finishing ? "dekh" : mode.ready ? "bol" : "ruk", level: mode.level)
        Text(status).font(.title3.weight(.medium)).padding(.top, 6)
          .fixedSize(horizontal: false, vertical: true)
        ScrollViewReader { scroll in
          ScrollView {
            VStack(alignment: .trailing, spacing: 10) {
              if !mode.text.isEmpty {
                Text(mode.text).font(.title3).foregroundStyle(Color.ink).textSelection(.enabled)
                  .padding(.horizontal, 18).padding(.vertical, 12)
                  .background(
                    .white,
                    in: UnevenRoundedRectangle(
                      topLeadingRadius: 24, bottomLeadingRadius: 24, bottomTrailingRadius: 6,
                      topTrailingRadius: 24))
              }
              if !mode.problem.isEmpty {
                Label(mode.problem, systemImage: "exclamationmark.triangle.fill")
                  .font(.subheadline.weight(.semibold)).foregroundStyle(Color.marigold)
              }
              if !mode.original.isEmpty {
                Text("Heard: \(mode.original)").font(.footnote).lineLimit(4)
                  .multilineTextAlignment(.trailing).textSelection(.enabled)
              }
              Color.clear.frame(height: 1).id("end")
            }.frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 40)
          }.scrollBounceBehavior(.basedOnSize).defaultScrollAnchor(.bottom)
            .onChange(of: mode.text) { _, _ in
              copied = false
              scroll.scrollTo("end")
            }
        }.padding(.vertical, 20)
        HStack {
          Button("Clear", systemImage: "trash.fill") { clearing = true }
            .disabled(mode.text.isEmpty || mode.recording || mode.finishing)
            .frame(maxWidth: .infinity)
          Button {
            if !mode.active {
              paused = false
              Task { await connect() }
            } else if mode.recording {
              mode.stopNote()
            } else {
              mode.startNote()
            }
          } label: {
            Image(
              systemName: mode.recording
                ? "stop.fill" : mode.active ? "mic.fill" : "mic.slash.fill"
            )
            .font(.system(size: 36, weight: .semibold))
            .foregroundStyle(mode.recording ? Color.rani : .ink)
            .frame(width: 96, height: 96)
            .background(mode.recording ? .white : Color.marigold, in: Circle())
          }.buttonStyle(Tap())
            .accessibilityLabel(
              mode.recording ? "Stop" : mode.active ? "Dictate a note" : "Turn on the mic")
            .disabled(mode.active && (!mode.ready || mode.finishing || !mode.current.isEmpty))
          Button(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc.fill")
          {
            UIPasteboard.general.string = mode.text
            copied = true
          }.disabled(mode.text.isEmpty || mode.recording || mode.finishing)
            .frame(maxWidth: .infinity)
        }.labelStyle(Stacked()).buttonStyle(Tap())
          .confirmationDialog("Clear this note?", isPresented: $clearing) {
            Button("Clear", role: .destructive) {
              mode.text = ""
              mode.original = ""
              mode.problem = ""
            }
          }
      }.padding(.horizontal, 24).padding(.vertical, 12).foregroundStyle(.white)
        .background(Color.rani.ignoresSafeArea())
        .preferredColorScheme(.dark)  // one look day and night, with a white status bar
        .sensoryFeedback(.impact, trigger: mode.recording)
        .onChange(of: lang) { _, _ in
          mode.end()
          Task { await connect() }
        }
        .sheet(isPresented: $settings) {
          Settings(
            lang: $lang,
            busy: mode.recording || mode.finishing || !mode.current.isEmpty
              || (mode.active && !mode.ready))
        }
        .task { await connect() }
        .onChange(of: phase) { _, p in
          if p == .active { Task { await connect() } }
          if p == .background { mode.stopNote() }
        }
        .onReceive(
          NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
        ) { notification in
          if (notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
            == AVAudioSession.InterruptionType.began.rawValue
          {
            mode.suspendForInterruption()
          } else {
            let raw = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let resume = AVAudioSession.InterruptionOptions(rawValue: raw).contains(.shouldResume)
            mode.interruptionEnded(resume: resume && !paused)
            if phase == .active && !paused { Task { await connect() } }
          }
        }
        .onReceive(
          NotificationCenter.default.publisher(
            for: AVAudioSession.mediaServicesWereResetNotification)
        ) { _ in
          mode.end()
          if !paused { mode.recover() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVAudioEngineConfigurationChange)) {
          _ in
          if mode.ready && !paused { mode.recover() }
        }
    }
  }
}

extension Color {
  static let rani = Color(red: 0.76, green: 0.09, blue: 0.36)
  static let marigold = Color(red: 1, green: 0.76, blue: 0.2)
  static let ink = Color(red: 0.17, green: 0.03, blue: 0.1)
}

/// A word whose last "o" stretches while you hold a sound, the way you'd type "boloooo".
struct StretchWord: View {
  let stem: String
  let level: Double
  @Environment(\.accessibilityReduceMotion) private var still

  var body: some View {
    HStack(alignment: .lastTextBaseline, spacing: 3) {
      Text(stem).font(.system(size: 104, weight: .heavy, design: .rounded)).fixedSize()
      Capsule().strokeBorder(lineWidth: 17)
        .frame(width: 58 + (still ? 0 : level * 110), height: 60)
        .alignmentGuide(.lastTextBaseline) { $0[.bottom] - 1 }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(.spring(duration: 0.18), value: level)
    .accessibilityHidden(true)  // the line below says the same in words
  }
}

struct Tap: ButtonStyle {
  @Environment(\.isEnabled) private var on
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
      .opacity(on ? 1 : 0.45).scaleEffect(configuration.isPressed ? 0.92 : 1)
      .animation(.spring(duration: 0.2), value: configuration.isPressed)
  }
}

struct Stacked: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    VStack(spacing: 6) {
      configuration.icon.font(.title3)
      configuration.title.font(.footnote.weight(.medium))
    }
  }
}

struct Settings: View {
  @Binding var lang: String
  let busy: Bool
  @Environment(\.dismiss) private var dismiss
  @State private var key = Box.get("apiKey")?.value ?? ""
  @State private var failed = false

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Picker("I speak", selection: $lang) {
            Text("Hinglish").tag("hi")
            Text("Only English").tag("en")
          }.disabled(busy)
        } footer: {
          Text("The mic stays on in the background so your keyboard can use it. Sound is thrown away until you tap the mic.")
        }
        Section {
          SecureField("OpenAI API key", text: $key)
            .textInputAutocapitalization(.never).autocorrectionDisabled()
          if failed { Text("Couldn't save the key.").foregroundStyle(.red) }
        } footer: {
          Text("Kept in this iPhone's Keychain. What you dictate is sent to OpenAI.")
        }
      }
      .tint(.marigold)
      .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        Button("Done") {
          let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
          if value.isEmpty { Box.clear("apiKey") } else {
            failed = !Box.put("apiKey", Packet("apiKey", value))
          }
          if !failed { dismiss() }
        }
      }
    }
  }
}
