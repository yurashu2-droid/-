"""アプリの録画（../footage）から、動画の各コマに映す画面を1枚ずつ取り出す（frames/ と frames.js）。

録画の先頭は緑一色で、緑が消えた瞬間が「鳴ってから0秒」。どのコマに何秒の画面を映すかは timeline.json の segs による。
"""
import json, shutil, subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import imageio_ffmpeg
import numpy as np
FF = imageio_ffmpeg.get_ffmpeg_exe(); FPS = 30; TAIL = .3  # 次の日へ切り替わる間も映しておく
here = Path(__file__).resolve().parent; src = here.parent / 'footage'; out = here / 'frames'
T = json.load(open(here / 'timeline.json'))

def zero(path):
    """緑が消える最初のコマ（秒）と全体の長さ。"""
    raw = subprocess.run([FF, '-v', 'error', '-i', str(path), '-vf', 'scale=4:8', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], capture_output=True, check=True).stdout
    a = np.frombuffer(raw, np.uint8).reshape(-1, 32, 3).astype(int); g = (a[..., 1] - a[..., 0] - a[..., 2]).mean(1) > 120
    assert g.any(), f'{path.name}: 同期用の緑の画面がない'
    return (np.where(g)[0][-1] + 1) / FPS, len(a) / FPS

def clip(d):
    name = d['clip']; log = json.load(open(src / f'{name}.json')); sec = log['elapsed']
    assert log['ending'] == f"{d['story']}_{d['rank']}" and int(sec) == d['sec'], (name, log['ending'], sec)
    z, total = zero(src / f'{name}.mp4'); tmp = out / name; tmp.mkdir(parents=True)
    a, b = int(np.floor(d['t0'] * FPS)), int(np.ceil((d['end'] + TAIL) * FPS)) + 1; x, y = zip(*d['segs']); x, y = [*x, x[-1] + 1], [*y, y[-1] + 1]
    want = [min(int(round((z + e) * FPS)), int(total * FPS) - 1) for e in np.interp(np.arange(a, b) / FPS, x, y)]
    use = sorted(set(want)); idx = {n: k + 1 for k, n in enumerate(use)}; script = tmp / 'sel.txt'; script.write_text("select='" + '+'.join(f'eq(n,{n})' for n in use) + "'")
    subprocess.run([FF, '-v', 'error', '-i', str(src / f'{name}.mp4'), '-filter_script:v', str(script), '-fps_mode', 'vfr', '-q:v', '2', str(tmp / '%04d.jpg')], check=True); script.unlink()
    assert len(list(tmp.glob('*.jpg'))) == len(use), name
    return dict(clip=name, first=a, img=[idx[n] for n in want])

shutil.rmtree(out, ignore_errors=True)
with ThreadPoolExecutor(4) as ex: days = list(ex.map(clip, T['days']))
(here / 'frames.js').write_text('const FOOTAGE=' + json.dumps(days))
print(sum(len(set(c['img'])) for c in days), 'コマ')
