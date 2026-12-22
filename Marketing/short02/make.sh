#!/usr/bin/env bash
# ショート動画2本目「1週間の目覚め」を作り直す。必要なもの: Node.js、ffmpeg、Python（numpy / scipy / pillow / imageio-ffmpeg）
set -euo pipefail
cd "$(dirname "$0")"
[[ -d ../short01/node_modules ]] || (cd ../short01 && npm install && npx playwright install chromium)
python3 mix.py                          # 音声とタイミング（timeline.json）。アプリの録画（../footage）もこのタイミングに従う
python3 footage.py                      # 録画から、動画の各コマに映す画面を取り出す（frames/）
node ../short01/render.mjs full         # 映像を4分割で同時に書き出す
printf "file 'seg%d.mp4'\n" 0 1 2 3 > list.txt
bash ../finish.sh list.txt audio.wav mezame_short_02.mp4
