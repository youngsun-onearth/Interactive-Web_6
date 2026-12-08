#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
project_root="$PWD"
release="$project_root/dist"
mkdir -p "$release"
build_dir="$(mktemp -d "$release/.build.XXXXXXXX")"
trap 'rm -rf "$build_dir"' EXIT

image_root="$build_dir/image"
app="$image_root/Desktop Tree.app"
contents="$app/Contents"
art="$contents/Resources/Artwork"
mkdir -p "$contents/MacOS" "$art"
cp Resources/Info.plist "$contents/"
plutil -lint "$contents/Info.plist"

sdk="$(xcrun --sdk macosx --show-sdk-path)"
for arch in arm64 x86_64; do
    xcrun swiftc -swift-version 5 -O -whole-module-optimization -suppress-warnings -Xlinker -x \
        -sdk "$sdk" -target "$arch-apple-macosx13.0" \
        Sources/*.swift -o "$build_dir/DesktopTree-$arch"
done
xcrun lipo -create "$build_dir/DesktopTree-arm64" "$build_dir/DesktopTree-x86_64" \
    -output "$contents/MacOS/DesktopTree"

if [[ -n "${TREE_ART_SOURCE:-}" ]]; then
    codesign --verify --deep --strict "$TREE_ART_SOURCE"
    previous_art="$TREE_ART_SOURCE/Contents/Resources"
    ditto "$previous_art/Artwork" "$art"
    cp "$previous_art/DesktopTree.icns" "$contents/Resources/DesktopTree.icns"
else
    "$contents/MacOS/DesktopTree" --build-assets "$art"
    iconset="$build_dir/DesktopTree.iconset"
    mkdir "$iconset"
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" "$art/icon.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
        sips -z "$((size * 2))" "$((size * 2))" "$art/icon.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$iconset" -o "$contents/Resources/DesktopTree.icns"
    rm "$art/icon.png"
fi

if [[ -n "${TREE_SIGN_IDENTITY:-}" ]]; then
    codesign --force --sign "$TREE_SIGN_IDENTITY" --options runtime --timestamp "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --deep --strict "$app"
xcrun lipo "$contents/MacOS/DesktopTree" -verify_arch arm64 x86_64

ln -s /Applications "$image_root/Applications"
hdiutil create -quiet -fs HFS+ -format ULMO -volname "Desktop Tree" -srcfolder "$image_root" "$build_dir/DesktopTree.dmg"
hdiutil verify -quiet "$build_dir/DesktopTree.dmg"

rm -rf "$release/Desktop Tree.app"
mv "$app" "$release/"
mv -f "$build_dir/DesktopTree.dmg" "$release/DesktopTree.dmg"
printf '%s\n' "$release/Desktop Tree.app" "$release/DesktopTree.dmg"
