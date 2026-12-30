#!/bin/bash
# Try the rewrite on this Mac: OPENAI_API_KEY must be set. ./try.sh ["sentence" ...]
set -euo pipefail
cd "$(dirname "$0")"
[[ -f MyStyle.swift ]] || cp Style.example.swift MyStyle.swift
mkdir -p .build/tests
swiftc Shared.swift Rewriter.swift MyStyle.swift Tests/live/main.swift -o .build/tests/live
exec .build/tests/live "$@"
