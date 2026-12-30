#!/bin/bash
# Modified from the original Apache 2.0 version; see LICENSE.
set -euo pipefail
cd "$(dirname "$0")"
[[ -f MyStyle.swift ]] || cp Style.example.swift MyStyle.swift
export PATH="/opt/homebrew/opt/rustup/bin:$PATH" DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build/tests
swiftc Shared.swift Rewriter.swift MyStyle.swift Tests/rewrite/main.swift -o .build/tests/rewrite
.build/tests/rewrite
if [[ ! -f hi.tzf || ! -f Bridge.h ]]; then
    echo "SKIPPED speech checks and iPhone build: run ./prepare.sh first (needs Rust and Xcode)"
    exit 0
fi
cargo build --offline --manifest-path .build/tinyasr/Cargo.toml --target-dir "$PWD/.build/target" --release --features c-api
cp en.tzf hi.tzf vad.onnx .build/tests/
swiftc -import-objc-header Bridge.h Decoder.swift Session.swift Tests/speech/main.swift \
    .build/target/release/libtinyasr.a -o .build/tests/speech
.build/tests/speech
xcodebuild -project HinglishKeyboard.xcodeproj -scheme HinglishKeyboard -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath .build/DerivedData CODE_SIGNING_ALLOWED=NO build
