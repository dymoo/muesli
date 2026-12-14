#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
pnpm build:worker
swift build -c release
out=dist/Muesli.app/Contents
rm -rf "$out/Resources/worker" "$out/Resources/web"
mkdir -p "$out/MacOS" "$out/Resources/bridge" "$out/Resources/web" dist/Muesli.iconset
cp "$(swift build -c release --show-bin-path)/Muesli" "$out/MacOS/"
swiftc -O -parse-as-library -D MUESLI_LOOKUP Sources/Muesli/Services/Retrieval.swift -o .build/MuesliLookup
cp .build/MuesliLookup "$out/MacOS/"
codesign --force --sign - "$out/MacOS/MuesliLookup"
cp LICENSE NOTICE "$out/Resources/"
cp -R .build/checkouts/FluidAudio/ThirdPartyLicenses "$out/Resources/"
cp .build/checkouts/FluidAudio/LICENSE "$out/Resources/ThirdPartyLicenses/FluidAudio-LICENSE"
cp assets/Info.plist "$out/"
cp bridge/{library,mcp,web}.mjs "$out/Resources/bridge/"
cp -R apps/worker/build/local/. "$out/Resources/web/"
sips -s format png assets/icon.svg --out dist/icon.png >/dev/null
for n in 16 32 128 256 512;do
 sips -z "$n" "$n" dist/icon.png --out "dist/Muesli.iconset/icon_${n}x$n.png" >/dev/null
 sips -z "$((2*n))" "$((2*n))" dist/icon.png --out "dist/Muesli.iconset/icon_${n}x$n@2x.png" >/dev/null
done
iconutil -c icns dist/Muesli.iconset -o "$out/Resources/Muesli.icns"
codesign --force --sign - dist/Muesli.app
codesign --verify --deep --strict dist/Muesli.app
