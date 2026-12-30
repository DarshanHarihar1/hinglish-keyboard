# AGENTS.md

An iPhone app and keyboard that type spoken Hinglish the way the user texts. Swift, no package dependencies. Setup steps are in [README.md](README.md), design choices in [docs/design.md](docs/design.md).

## How it fits together

1. `Keyboard.swift` (the keyboard) asks the app to start and stop. iOS keyboards can't use the microphone, so the app owns it.
2. `KeyboardMode.swift` keeps the mic running in the background and drops audio until dictation starts.
3. `Decoder.swift` and `Session.swift` transcribe on the phone with TinyASR.
4. `Rewriter.swift` sends the transcript to OpenAI, and the keyboard inserts the reply.

The app and keyboard talk only through `Box` in `Shared.swift`, a shared Keychain group. The keyboard needs Full Access to read it. `Voice.swift` is the app's screen and Settings.

## Commands

- `./prepare.sh`: downloads and builds TinyASR and its models. Run it once. Needs Rust and Xcode.
- `./test.sh`: run before every commit. The rewrite checks need no key or internet. After `prepare.sh` it also checks the speech models and builds the iPhone app.
- `./try.sh "a sentence"`: calls the real API, needs `OPENAI_API_KEY` and costs money. Use it after changing the prompt.

## Rules

- Never commit `MyStyle.swift`, `Local.xcconfig`, API keys or real messages. The first two are git-ignored. Keep `Style.example.swift` neutral.
- If you add a setting to `Style.example.swift`, add it to `MyStyle.swift` too, or the app won't build.
- The API key belongs in the Keychain, entered in the app. Never put it in code.
- Never lose what was said. If the rewrite fails, insert the original transcript and say why.
- The rewrite must not translate, answer the message, or change names, numbers, dates or times.
- Add new Swift files to `HinglishKeyboard.xcodeproj`, and to the `swiftc` lines in `test.sh` and `try.sh` if the rewrite uses them.
- Don't edit generated files: `Bridge.h`, `libtinyasr.a`, `*.tzf`, `vad.onnx`.
- Keep `LICENSE` and the "Modified from the original" lines. Apache 2.0 requires them.
- Check keyboard and microphone changes on a real iPhone. The simulator can't show everything.
- Keep commits small, with a short imperative message and no AI co-author lines.
