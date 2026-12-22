"""アプリの録画（../footage）から、動画の各コマに映す画面を1枚ずつ取り出す（frames/ と frames.js）。

録画はゆっくり動かして撮ってある。画面の下端のバーコードでコマごとの時刻がわかるので、必要な時刻のコマを拾う。
"""
import io, json, shutil, subprocess
from bisect import bisect_right
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import imageio_ffmpeg
import numpy as np
from PIL import Image
from timecode import lag, times
FF = imageio_ffmpeg.get_ffmpeg_exe(); FPS = 30; TAIL = .3  # 次の日へ切り替わる間も映しておく
here = Path(__file__).resolve().parent; src = here.parent / 'footage'; out = here / 'frames'
T = json.load(open(here / 'timeline.json'))

def frames(path, w, h):
    p = subprocess.Popen([FF, '-v', 'error', '-i', str(path), '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    while len(b := p.stdout.read(w * h * 3)) == w * h * 3: yield np.frombuffer(b, np.uint8).reshape(h, w, 3)
    p.wait()

def clip(d):
    name = d['clip']; path = src / f'{name}.mp4'; log = json.load(open(src / f'{name}.json')); ts = times(path); worst = lag(ts, d, log)
    assert log['ending'] == f"{d['story']}_{d['rank']}" and worst < .3, (name, log['ending'], worst)
    clock, index = zip(*((t, i) for i, t in enumerate(ts) if t is not None))
    a, b = int(np.floor(d['t0'] * FPS)), int(np.ceil((d['end'] + TAIL) * FPS)) + 1
    want = [index[max(0, bisect_right(clock, f / FPS - d['t0'] + .005) - 1)] for f in range(a, b)]; use = set(want); tmp = out / name; tmp.mkdir(parents=True)
    w, h = Image.open(io.BytesIO(subprocess.run([FF, '-v', 'error', '-i', str(path), '-frames:v', '1', '-f', 'image2pipe', '-c:v', 'png', '-'], capture_output=True, check=True).stdout)).size
    for i, f in enumerate(frames(path, w, h)):
        if i in use: Image.fromarray(f).save(tmp / f'{i:05d}.jpg', quality=93)
        if i >= max(use): break
    print(f"{name}: 目覚め{log['elapsed']:.2f}秒 最長の詰まり{worst:.2f}秒 使うコマ{len(use)}")
    return dict(clip=name, first=a, img=want)

shutil.rmtree(out, ignore_errors=True)
with ThreadPoolExecutor(4) as ex: days = list(ex.map(clip, T['days']))
(here / 'frames.js').write_text('const FOOTAGE=' + json.dumps(days))
