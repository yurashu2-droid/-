"""録画の各コマが「その日の何秒目」かを、画面のいちばん下のバーコード（アプリの TimeStrip）から読む。

単独で動かすと、録画1本の描画の詰まり（同じ画面のまま進んだ時間の最大。1/100秒）を表示する:
    python3 timecode.py 録画.mp4 曜日の名前 記録.json
"""
import json, subprocess, sys
from pathlib import Path
import imageio_ffmpeg

def times(path):
    """コマごとの秒。鳴る前など、バーコードがないコマは None"""
    raw = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), '-v', 'error', '-i', str(path), '-vf', 'crop=384:6:210:ih-9,scale=12:1:flags=area,format=gray',
                          '-f', 'rawvideo', '-'], capture_output=True, check=True).stdout
    out = []
    for i in range(0, len(raw), 12):
        b = raw[i:i + 12]; ok = b[0] > 165 and b[11] < 90 and all(v > 165 or v < 90 for v in b)
        out.append(sum((v > 128) << k for k, v in enumerate(b[1:11])) / 100 if ok else None)
    return out

def lag(ts, day, log):
    """目覚めの前後で、画面が止まっていた時間の最大（秒）。目覚めが予定より遅れた分も含める"""
    wake = day['wake'] - day['t0']; seen = sorted({t for t in ts if t is not None and t <= wake + .5})
    late = abs(log['elapsed'] - day['wake_sec'])
    if not seen or seen[-1] < wake + .4: return 9.98
    return max([b - a for a, b in zip(seen, seen[1:]) if b > .35] + [late])

if __name__ == '__main__':
    days = json.load(open(Path(__file__).with_name('timeline.json')))['days']
    print(round(100 * lag(times(sys.argv[1]), next(d for d in days if d['clip'] == sys.argv[2]), json.load(open(sys.argv[3])))))
