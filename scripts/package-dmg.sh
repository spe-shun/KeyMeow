#!/bin/sh
set -eu

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 path/to/KeyMeow.app path/to/output.dmg" >&2
    exit 2
fi
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
app=$(CDPATH= cd -- "$1" && pwd -P)
plist="$app/Contents/Info.plist"
background="$root/packaging/installer-background.png"
version=$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$plist")
icon=$(/usr/bin/plutil -extract CFBundleIconFile raw "$plist")
case "$icon" in *.icns) ;; *) icon="$icon.icns" ;; esac
case "$2" in *.dmg) ;; *) echo "Expected an output path ending in .dmg" >&2; exit 2 ;; esac

if [ -e "$2" ] || [ -L "$2" ]; then
    echo "Output already exists: $2" >&2
    exit 1
fi
mkdir -p -- "$(dirname -- "$2")"
outdir=$(CDPATH= cd -- "$(dirname -- "$2")" && pwd -P)
output="$outdir/$(basename -- "$2")"
work=$(mktemp -d "$outdir/.keymeow-dmg.XXXXXXXX")
cleanup() {
    if [ -d "$work/verify" ] &&
       [ "$(/usr/bin/stat -f %d "$work/verify")" != "$(/usr/bin/stat -f %d "$work")" ]; then
        /usr/bin/hdiutil detach "$work/verify" >/dev/null || return 1
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

/usr/bin/codesign --verify --deep --strict "$app"
size=$(/usr/bin/sips -g pixelWidth -g pixelHeight "$background" | awk '/pixelWidth:/{w=$2} /pixelHeight:/{h=$2} END{print w "x" h}')
if [ "$size" != 1560x864 ]; then
    echo "Expected a 1560×864 installer background, got $size" >&2
    exit 1
fi
# Both TIFF representations occupy 780×432 points in Finder.
/usr/bin/sips -z 432 780 -s format tiff -s dpiWidth 72 -s dpiHeight 72 \
    "$background" --out "$work/background-1x.tiff" >/dev/null
/usr/bin/sips -s format tiff -s dpiWidth 144 -s dpiHeight 144 \
    "$background" --out "$work/background-2x.tiff" >/dev/null
/usr/bin/tiffutil -catnosizecheck "$work/background-1x.tiff" "$work/background-2x.tiff" \
    -out "$work/background.tiff"

uvx --from dmgbuild==1.6.7 dmgbuild --no-hidpi -s "$root/packaging/dmg-settings.py" \
    -D "app=$app" -D "volume_icon=$app/Contents/Resources/$icon" \
    -D "background=$work/background.tiff" "KeyMeow $version" "$work/installer.dmg"
/usr/bin/hdiutil verify "$work/installer.dmg" >/dev/null
mkdir "$work/verify"
/usr/bin/hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$work/verify" "$work/installer.dmg" >/dev/null
/usr/bin/codesign --verify --deep --strict "$work/verify/KeyMeow.app"
test "$(readlink "$work/verify/Applications")" = /Applications
/usr/bin/hdiutil detach "$work/verify" >/dev/null
# Publish only a complete image, and fail if a concurrent build already placed one here.
/bin/link "$work/installer.dmg" "$output"
printf 'Built %s\n' "$output"
