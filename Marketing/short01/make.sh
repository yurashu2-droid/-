#!/usr/bin/env bash
# ショート動画1本目を作り直す。必要なもの: Node.js、ffmpeg、Python（numpy / scipy / imageio-ffmpeg）
set -euo pipefail
cd "$(dirname "$0")"
[[ -d node_modules ]] || { npm install; npx playwright install chromium; }
python3 mix.py            # 音声とタイミング（timeline.json）
node render.mjs full      # 映像を4分割で同時に書き出す
printf "file 'seg%d.mp4'\n" 0 1 2 3 > list.txt
ffmpeg -y -loglevel error -f concat -safe 0 -i list.txt -i audio.wav -c:v copy \
  -af "loudnorm=I=-14:TP=-1.2:LRA=11,aresample=48000" -c:a aac -b:a 192k -movflags +faststart -shortest mezame_short_01.mp4
echo "mezame_short_01.mp4"
