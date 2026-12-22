#!/usr/bin/env bash
# 使い方: finish.sh 映像 音声.wav 出力.mp4
# 映像は mp4 か、分割した mp4 の一覧（.txt）。音量をSNS向け（約-14 LUFS、ピーク-1dB以下）にそろえて合体し、測った値を表示する
set -euo pipefail
in=(-i "$1"); [[ "$1" == *.txt ]] && in=(-f concat -safe 0 -i "$1")
ffmpeg -y -loglevel error "${in[@]}" -i "$2" -map 0:v -map 1:a -c:v copy \
  -af "aresample=192000,highpass=f=60,acompressor=threshold=-22dB:ratio=4:attack=3:release=90,volume=12dB,alimiter=limit=0.76:attack=1:release=40:level=disabled,aresample=48000" \
  -c:a aac -b:a 256k -movflags +faststart -shortest "$3"
ffmpeg -hide_banner -i "$3" -vn -af loudnorm=print_format=summary -f null - 2>&1 | grep -E "Input (Integrated|True Peak)"
