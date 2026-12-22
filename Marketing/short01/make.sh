#!/usr/bin/env bash
# ショート動画1本目を作り直す。必要なもの: Node.js、ffmpeg、Python（numpy / scipy / imageio-ffmpeg）
set -euo pipefail
cd "$(dirname "$0")"
[[ -d node_modules ]] || { npm install; npx playwright install chromium; }
python3 mix.py            # 音声とタイミング（timeline.json）
node render.mjs full      # 映像を4分割で同時に書き出す
printf "file 'seg%d.mp4'\n" 0 1 2 3 > list.txt
bash ../finish.sh list.txt audio.wav mezame_short_01.mp4
