#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
target="$(uname -m)-apple-macos13.0"
xcrun clang -target "$target" -O2 -c Sources/Transport.c -o build/transport-tests.o
xcrun swiftc -target "$target" -swift-version 5 -import-objc-header Sources/Transport.h \
    Sources/I18n.swift Sources/Core.swift Sources/Monitor.swift Sources/Traffic.swift Tests/Checks.swift \
    build/transport-tests.o -lcurl -o build/checks
build/checks
