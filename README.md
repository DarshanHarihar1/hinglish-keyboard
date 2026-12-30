# Hinglish keyboard

Speak Hinglish on an iPhone and get it typed the way you text: Hinglish stays Hinglish, English stays English. TinyASR transcribes on the phone, then OpenAI rewrites the text in your spelling. See [docs/design.md](docs/design.md).

## Try the rewrite on a Mac

Set `OPENAI_API_KEY` in your terminal, then run `./try.sh` or `./try.sh "your sentence"`.

## Make it write like you

`./prepare.sh` or `./try.sh` creates `MyStyle.swift` from `Style.example.swift`. Describe how you text in `style`: spellings, capitals, punctuation, slang. You can also add pairs to `examples`:

```
Input: what you say
Output: how you type it
```

Both are sent to OpenAI with every dictation. Git ignores the file, so your style stays on your computer.

## Put it on an iPhone

With a free Apple account the app stops opening after 7 days; run it from Xcode again to renew it.

Needs iOS 17+, Xcode 16+, Rust (`brew install rustup`) and an Apple account for signing.

1. `rustup target add aarch64-apple-ios`, then `./prepare.sh`.
2. Create `Local.xcconfig` with `APP_ID = your.unique.id` and `DEVELOPMENT_TEAM = YOURTEAMID`.
3. Open `HinglishKeyboard.xcodeproj`, choose your iPhone and press Run.
4. In the app, allow the microphone, open Settings (the gear), and add your own OpenAI API key. OpenAI bills you for what you use.
5. In iPhone Settings → General → Keyboard → Keyboards, add **Hinglish**, then tap it and turn on **Allow Full Access**. The keyboard needs it to reach the app.

The microphone stays on in the background until you tap the pause button in the app. Idle audio is discarded.

## Check it

`./test.sh` tests the rewrite code against a fake server. After `./prepare.sh` it also loads the speech models and builds the iPhone app.

## License

[Apache 2.0](LICENSE). Includes modified Apache 2.0 code, the project files among it. `prepare.sh` downloads [TinyASR](https://github.com/dkaraush/tinyasr) and its models, also Apache 2.0.
