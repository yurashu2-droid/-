"""アプリの録画（../footage）から、動画の各コマに映す画面を1枚ずつ取り出す（frames/ と frames.js）。

録画は先頭が緑一色で、緑が消えた瞬間がその日の始まり。4分の1の速さで撮ってあるので、4倍速で拾う。
"""
import io, json, shutil, subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import imageio_ffmpeg
import numpy as np
from PIL import Image
FF = imageio_ffmpeg.get_ffmpeg_exe(); FPS = 30; SLOW = 4; TAIL = .3  # 次の日へ切り替わる間も映しておく
here = Path(__file__).resolve().parent; src = here.parent / 'footage'; out = here / 'frames'
T = json.load(open(here / 'timeline.json'))

def frames(path, vf, w, h):
    p = subprocess.Popen([FF, '-v', 'error', '-i', str(path), '-vf', vf, '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], stdout=subprocess.PIPE)
    while len(b := p.stdout.read(w * h * 3)) == w * h * 3: yield np.frombuffer(b, np.uint8).reshape(h, w, 3)
    p.wait()

def clip(d):
    name = d['clip']; path = src / f'{name}.mp4'; log = json.load(open(src / f'{name}.json'))
    assert log['ending'] == f"{d['story']}_{d['rank']}" and abs(log['elapsed'] - d['wake_sec']) < .3, (name, log['ending'], log['elapsed'])
    small = np.array([f.astype(int).mean((0, 1)) for f in frames(path, 'scale=4:8', 4, 8)]); green = np.where(small[:, 1] - small[:, 0] - small[:, 2] > 120)[0]
    assert len(green), f'{name}: 同期用の緑の画面がない'
    zero = green[-1] + 1; a, b = int(np.floor(d['t0'] * FPS)), int(np.ceil((d['end'] + TAIL) * FPS)) + 1
    want = [min(len(small) - 1, zero + max(0, round((f / FPS - d['t0']) * SLOW * FPS))) for f in range(a, b)]; use = sorted(set(want)); tmp = out / name; tmp.mkdir(parents=True)
    w, h = Image.open(io.BytesIO(subprocess.run([FF, '-v', 'error', '-i', str(path), '-frames:v', '1', '-f', 'image2pipe', '-c:v', 'png', '-'], capture_output=True, check=True).stdout)).size
    need = zero + round((d['end'] - d['t0']) * SLOW * FPS); assert need <= len(small) + FPS, f'{name}: 緑が消えたあとの録画が{(need - len(small)) / FPS:.0f}秒足りない（画面が固まっていた）'
    left = set(use)
    for i, f in enumerate(frames(path, 'null', w, h)):
        if i in left: Image.fromarray(f).save(tmp / f'{i:05d}.jpg', quality=93)
        if i >= use[-1]: break
    print(f"{name}: 録画{len(small) / FPS:.0f}秒 目覚め{log['elapsed']:.2f} 使うコマ{len(use)}")
    return dict(clip=name, first=a, img=want)

shutil.rmtree(out, ignore_errors=True)
with ThreadPoolExecutor(4) as ex: days = list(ex.map(clip, T['days']))
(here / 'frames.js').write_text('const FOOTAGE=' + json.dumps(days))
