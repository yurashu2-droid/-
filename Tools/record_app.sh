#!/usr/bin/env bash
# 本物のアプリをシミュレータで動かし、画面写真を撮る（macOS + Xcode 26）。
# 使い方: bash Tools/record_app.sh 出力先フォルダ [device=iPhone_SE] クリップ名...
#   クリップ名: looks-dark looks-isekai looks-hero（全画面の確認用。小さなJPEG）/ stills（App Store用の静止画）
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$1"; shift; DEVICE=""; [[ "${1:-}" == device=* ]] && { DEVICE="${1#device=}"; DEVICE="${DEVICE//_/ }"; shift; }; export DEVICE
 mkdir -p "$OUT" build
APPID=com.raitoworks.mezame.wake

UDID=$(python3 - <<'PY'
import json, os, subprocess
run = lambda *a: subprocess.run(["xcrun", "simctl", *a], capture_output=True, text=True, check=True).stdout
runtimes = [r for r in json.loads(run("list", "-j", "runtimes"))["runtimes"] if r["isAvailable"] and r["name"].startswith("iOS")]
for r in sorted(runtimes, key=lambda r: [int(x) for x in r["version"].split(".")], reverse=True):
    types = {t["name"]: t["identifier"] for t in r.get("supportedDeviceTypes", [])}
    want = os.environ["DEVICE"]
    name = next((n for n in types if n.startswith(want)), None) if want else next((n for n in ("iPhone 17", "iPhone 16", "iPhone 15") if n in types), None)
    if name:
        import sys; print(r["name"], name, file=sys.stderr)
        print(run("create", "MEZAME-rec", types[name], r["identifier"]).strip()); break
PY
)
[[ -n "$UDID" ]] || { echo "ERROR: 使えるiOSシミュレータがありません" >&2; exit 2; }
trap 'xcrun simctl shutdown "$UDID" || true; xcrun simctl delete "$UDID" || true' EXIT
xcrun simctl boot "$UDID"   # 起動はビルドと同時に進む

xcodebuild -project MEZAME.xcodeproj -scheme MEZAME -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/Sim \
  ARCHS="$(uname -m)" ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO build > build/sim-build.log 2>&1 \
  || { grep -E "error:" build/sim-build.log | sort -u | head -40 | sed -E 's#^/[^:]*/(Mezame/[^:]+):([0-9]+):[0-9]+: error: (.*)#::error file=\1,line=\2::\3#'; exit 3; }
xcrun simctl bootstatus "$UDID" -b > /dev/null
xcrun simctl install "$UDID" build/Sim/Build/Products/Debug-iphonesimulator/MEZAME.app

launch() { xcrun simctl launch --terminate-running-process "$UDID" $APPID -AppleLanguages '(ja)' -AppleLocale ja_JP "$@" > /dev/null; }
bar() { xcrun simctl status_bar "$UDID" override --time "$1" --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3; }

week=(isekai_3:14 dark_2:24 hero_2:34 isekai_1:66 hero_1:78 isekai_0:91 dark_0:92)
have() { local IFS=,; echo "${week[*]:0:$1}"; }

for c in "$@"; do
  case $c in
    looks-dark|looks-isekai|looks-hero)
      s=${c#looks-}
      bar 6:30; mkdir -p "$OUT/looks"; pre="${DEVICE:+small_}"
      data=$(xcrun simctl get_app_container "$UDID" $APPID data)
      shot() { local name="$pre$1"; shift; rm -f "$data/Documents/demo-ready"; launch "$@"
        for _ in $(seq 120); do [[ -e "$data/Documents/demo-ready" ]] && break; sleep .5; done  # 画面が出て3秒たつのを待つ
        xcrun simctl io "$UDID" screenshot build/shot.png > /dev/null; sips -s format jpeg -s formatOptions 75 -Z 1200 build/shot.png --out "$OUT/looks/$name.jpg" > /dev/null; }
      shot "home_$s" -demo home -story $s -clock 23:12 -have "$(have 7)"
      shot "collection_$s" -demo collection -story $s -clock 8:05 -have "$(have 4)"
      shot "ring_$s" -demo still -story $s -at 10
      shot "burn_$s" -demo still -story $s -at 74
      shot "late_$s" -demo still -story $s -at 90
      shot "setup_$s" -demo setup -story $s
      shot "offer_$s" -demo offer -story $s
      shot "off_$s" -demo off -story $s
      for r in 3 2 1 0; do shot "end_${s}_$r" -demo end -story $s -ending ${s}_$r; done
      shot "card_$s" -demo card -story $s -ending ${s}_3 ;;
    stills)
      for s in dark isekai hero; do
        bar 23:12; launch -demo home -story $s -clock 23:12 -have "$(have 7)"; sleep 6; xcrun simctl io "$UDID" screenshot "$OUT/home_$s.png"
        bar 8:05; launch -demo collection -story $s -clock 8:05 -have "$(have 7)"; sleep 5; xcrun simctl io "$UDID" screenshot "$OUT/collection_$s.png"
      done ;;
    *) echo "不明なクリップ: $c" >&2; exit 2 ;;
  esac
done
ls -la "$OUT"
