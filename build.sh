#!/bin/bash
# Builds the screen savers into build/. "./build.sh install" also puts them in ~/Library/Screen Savers.
set -euo pipefail
cd "$(dirname "$0")"
sdk="$(xcrun --show-sdk-path)"
toolchain="$(dirname "$(dirname "$(xcrun -f swiftc)")")"
target=arm64-apple-macos14.0
mkdir -p build/obj

# Marquee's System font is Microsoft's, so it isn't in Git. Take it from the Windows source next to this folder.
font=Resources/VGASYS.FNT
original=../source/win31/win31/core/fonts/system/vga/VGASYS.FNT
if [ ! -f "$font" ] && [ -f "$original" ]; then mkdir -p Resources; cp "$original" "$font"; fi
[ -f "$font" ] || echo "No $font: Marquee will use a Mac font in place of System."

# The thumbnails are the savers' own pictures.
swift build -c release
bin="$(swift build -c release --show-bin-path)"
preview="$bin/Preview"
"$preview" thumbnails Resources build/obj

# name shown in System Settings | module | view class
one() {
  local name="$1" module="$2" view="$3" c
  # Each saver is its own module: macOS can load several into one process, where class names must differ.
  xcrun swiftc -O -wmo -parse-as-library -swift-version 5 -target "$target" -sdk "$sdk" \
    -module-name "$module" -emit-object -o "build/obj/$module.o" Sources/Savers/*.swift
  c="build/$name.saver/Contents"
  mkdir -p "$c/MacOS" "$c/Resources"
  xcrun clang -bundle -target "$target" -isysroot "$sdk" -fobjc-link-runtime "build/obj/$module.o" -o "$c/MacOS/$module" \
    -L"$sdk/usr/lib/swift" -L"$toolchain/lib/swift/macosx" -framework ScreenSaver -framework AppKit -framework QuartzCore
  cp "build/obj/$module.png" "$c/Resources/thumbnail.png"
  cp "build/obj/$module@2x.png" "$c/Resources/thumbnail@2x.png"
  if [ "$module" = Marquee ] && [ -f "$font" ]; then cp "$font" "$c/Resources/"; fi
  cat > "$c/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundleDisplayName</key><string>$name</string>
  <key>CFBundleIdentifier</key><string>local.win31.saver.$module</string>
  <key>CFBundleExecutable</key><string>$module</string>
  <key>CFBundlePackageType</key><string>BNDL</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleShortVersionString</key><string>3.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSPrincipalClass</key><string>$module.$view</string>
</dict></plist>
P
  # The options are an app of their own inside the saver.
  if [ "$module" != BlankScreen ]; then
    local a="$c/Resources/Setup.app/Contents"
    mkdir -p "$a/MacOS"
    cp "$bin/Setup" "$a/MacOS/Setup"
    cat > "$a/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$name Setup</string>
  <key>CFBundleIdentifier</key><string>local.win31.saver.$module.setup</string>
  <key>CFBundleExecutable</key><string>Setup</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>3.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>SaverModule</key><string>$module</string>
</dict></plist>
P
    codesign --force --sign - "$c/Resources/Setup.app"
  fi
  codesign --force --sign - "build/$name.saver"
  echo "Built build/$name.saver"
}
jobs=()
while IFS='|' read -r name module view; do
  one "$name" "$module" "$view" &
  jobs+=($!)
done <<'L'
Starfield Simulation|StarfieldSimulation|StarfieldView
Flying Windows|FlyingWindows|FlyingWindowsView
Mystify|Mystify|MystifyView
Marquee|Marquee|MarqueeView
Blank Screen|BlankScreen|BlankScreenView
L
for j in "${jobs[@]}"; do wait "$j"; done

if [ "${1:-}" = install ]; then
  dest="$HOME/Library/Screen Savers"
  mkdir -p "$dest"
  for s in build/*.saver; do ditto "$s" "$dest/$(basename "$s")"; done
  echo "Installed in $dest. If you were updating, log out and back in so macOS loads the new copies."
fi
