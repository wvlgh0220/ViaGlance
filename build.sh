#!/bin/bash
set -eu
cd "$(dirname "$0")"
out="build/ViaGlance.app"
mkdir -p "$out/Contents/MacOS" "$out/Contents/Resources"
cp AppInfo.plist "$out/Contents/Info.plist"
cp -R Resources/. "$out/Contents/Resources/"
plutil -lint "$out/Contents/Info.plist"
export CLANG_MODULE_CACHE_PATH="$PWD/build/ModuleCache"
mkdir -p build; xcrun swift Icon.swift
iconutil -c icns build/Outlet.iconset -o "$out/Contents/Resources/Outlet.icns"
for arch in arm64 x86_64; do
    target="$arch-apple-macos13.0"
    xcrun clang -target "$target" -O2 -c Sources/Transport.c -o "build/C-$arch.o"
    xcrun swiftc -swift-version 5 -target "$target" -module-name ViaGlance -O -whole-module-optimization -import-objc-header Sources/Transport.h Sources/*.swift "build/C-$arch.o" -lcurl -o "build/app-$arch"
done
xcrun lipo -create build/app-arm64 build/app-x86_64 -output "$out/Contents/MacOS/ViaGlance"
strip -x "$out/Contents/MacOS/ViaGlance"
codesign --force --sign - --timestamp=none "$out"
codesign --verify --deep --strict --verbose=1 "$out"
lipo -archs "$out/Contents/MacOS/ViaGlance"
