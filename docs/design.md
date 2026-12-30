# Hinglish keyboard: design

**Goal.** Speak Hinglish on an iPhone, get it typed the way you text, in any app. Hinglish stays Hinglish in English letters; English stays English.
Built from source for personal use. Not an App Store product.

## Approaches considered

| Approach | Trade-off |
| --- | --- |
| **Cloud API rewrite (chosen)** | About 1–2 s and needs internet; transcript text leaves the phone |
| Small local model (Qwen 3.5 2B) | Private, but iOS blocks GPU use in the background, and small models are weaker at Hinglish |
| Apple's on-device model | Needs iPhone 15 Pro or newer |

## How it works

1. The keyboard asks the app to start and stop listening. The app owns the microphone, because iOS keyboards can't use it.
2. TinyASR (stock Hindi pack, no fine-tuning) transcribes on the phone. The live transcript shows above the keys only.
3. On Stop, the app sends the transcript, and a prompt with the style from `MyStyle.swift`, to OpenAI (GPT-6 Luna with reasoning off).
4. The keyboard inserts the text.

- **Look:** rani pink and marigold. The last "o" of the big word stretches with the voice.
- **One style:** no translation and no modes.
- **Failure:** no key, no internet, an error, a refusal, or a timeout (5 s, longer for long dictation) inserts the original transcript and says why. The app also keeps the last original.
- **Privacy:** audio stays on the phone. The API key is in the Keychain. `MyStyle.swift` is git-ignored.

## Not included

Fine-tuning, a local rewrite model, a full typing keyboard, accounts, a server.
