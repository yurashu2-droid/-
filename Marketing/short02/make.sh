#!/usr/bin/env bash
# ショート動画2本目「1週間の目覚め」を作り直す。必要なもの: Node.js、ffmpeg、Python（numpy / scipy / imageio-ffmpeg）
set -euo pipefail
cd "$(dirname "$0")"
[[ -d ../short01/node_modules ]] || (cd ../short01 && npm install && npx playwright install chromium)
python3 mix.py                          # 音声とタイミング（timeline.json）。画面は screen.js がこのとおりに描く
node ../short01/render.mjs full         # 映像を4分割で同時に書き出す
printf "file 'seg%d.mp4'\n" 0 1 2 3 > list.txt
bash ../finish.sh list.txt audio.wav mezame_short_02.mp4
