#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 3 ]; then
  echo "Usage: $0 <input.ipa> <Spark.dylib> <output-unsigned.ipa>"
  exit 1
fi

INPUT_IPA="$1"
DYLIB_PATH="$2"
OUTPUT_IPA="$3"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "[*] Unpacking IPA..."
unzip -q "$INPUT_IPA" -d "$WORK_DIR/extracted"

APP_DIR=$(find "$WORK_DIR/extracted/Payload" -maxdepth 1 -name "*.app" | head -n 1)
if [ -z "$APP_DIR" ]; then
  echo "[!] No .app bundle found inside Payload/"
  exit 1
fi

if [ -x /usr/libexec/PlistBuddy ]; then
  BIN_NAME=$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$APP_DIR/Info.plist")
else
  BIN_NAME=$(python3 -c "import plistlib; print(plistlib.load(open('$APP_DIR/Info.plist', 'rb'))['CFBundleExecutable'])")
fi
BIN_PATH="$APP_DIR/$BIN_NAME"

echo "[*] Copying Spark.dylib into Frameworks/..."
mkdir -p "$APP_DIR/Frameworks"
cp "$DYLIB_PATH" "$APP_DIR/Frameworks/Spark.dylib"

echo "[*] Injecting LC_LOAD_DYLIB into $BIN_NAME..."
if [ "$(uname -s)" = "Darwin" ]; then
  if ! command -v insert_dylib >/dev/null 2>&1; then
    git clone --depth 1 https://github.com/tyilo/insert_dylib.git "$WORK_DIR/insert_dylib"
    cc -O2 "$WORK_DIR/insert_dylib/insert_dylib/main.c" -o "$WORK_DIR/insert_dylib_bin"
    INSERT_BIN="$WORK_DIR/insert_dylib_bin"
  else
    INSERT_BIN="$(command -v insert_dylib)"
  fi
  "$INSERT_BIN" --strip-codesig --all-yes "@executable_path/Frameworks/Spark.dylib" "$BIN_PATH" "$BIN_PATH.patched"
  mv "$BIN_PATH.patched" "$BIN_PATH"
else
  python3 -c "import lief" >/dev/null 2>&1 || python3 -m pip install --break-system-packages -q lief
  python3 - "$BIN_PATH" <<'PYEOF'
import sys, lief
p = sys.argv[1]
fat = lief.MachO.parse(p)
b = fat.at(0) if hasattr(fat, "at") else fat
b.remove_signature()
b.add_library("@executable_path/Frameworks/Spark.dylib")
b.write(p)
PYEOF
fi
chmod +x "$BIN_PATH"

echo "[*] Updating CFBundleDisplayName -> Spark & AppIcon..."
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ICON_SRC="$SCRIPT_DIR/../assets/spark_icon.png"
if [ -f "$ICON_SRC" ]; then
  cp "$ICON_SRC" "$APP_DIR/AppIcon60x60@2x.png"
  cp "$ICON_SRC" "$APP_DIR/AppIcon60x60@3x.png"
  cp "$ICON_SRC" "$APP_DIR/AppIcon76x76@2x~ipad.png"
fi
if [ -x /usr/libexec/PlistBuddy ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName Spark" "$APP_DIR/Info.plist" || \
    /usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string Spark" "$APP_DIR/Info.plist"
else
  python3 -c "
import plistlib
p = '$APP_DIR/Info.plist'
d = plistlib.load(open(p, 'rb'))
d['CFBundleDisplayName'] = 'Spark'
d['CFBundleIcons'] = {'CFBundlePrimaryIcon': {'CFBundleIconFiles': ['AppIcon60x60'], 'UIPrerenderedIcon': True}}
d['CFBundleIcons~ipad'] = {'CFBundlePrimaryIcon': {'CFBundleIconFiles': ['AppIcon60x60', 'AppIcon76x76'], 'UIPrerenderedIcon': True}}
plistlib.dump(d, open(p, 'wb'))
"
fi

echo "[*] Repackaging unsigned IPA -> $OUTPUT_IPA..."
(cd "$WORK_DIR/extracted" && zip -qry "$OLDPWD/$OUTPUT_IPA" Payload)
echo "[+] Done: $OUTPUT_IPA (ready to sign with ESign / Feather / Sideloadly / zsign)"
