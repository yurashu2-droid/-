"""アプリの録画（../footage）から、動画の各コマに映す画面を1枚ずつ取り出す。

録画の先頭は緑一色で、緑が消えた瞬間が「鳴ってから0秒」。鳴っている間は早送りし、
起きる直前の RT 秒と、結末の画面は実際の速さで見せる。結果は frames/ と frames.js。
"""
import json, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import imageio_ffmpeg
import numpy as np
FF = imageio_ffmpeg.get_ffmpeg_exe(); FPS = 30; RT = 1.7
here = Path(__file__).resolve().parent; src = here.parent / 'footage'; out = here / 'frames'
T = json.load(open(here / 'timeline.json')); names = 'mon tue wed thu fri sat sun'.split()

def zero(path):
    """緑が消える最初のコマ（秒）。"""
    raw = subprocess.run([FF, '-v', 'error', '-i', str(path), '-vf', 'scale=4:8', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], capture_output=True, check=True).stdout
    a = np.frombuffer(raw, np.uint8).reshape(-1, 32, 3).astype(int); g = (a[..., 1] - a[..., 0] - a[..., 2]).mean(1) > 120
    assert g.any(), f'{path.name}: 同期用の緑の画面がない'
    return (np.where(g)[0][-1] + 1) / FPS, len(a) / FPS

def elapsed_at(t, d, sec):
    """動画の時刻 t に、アプリの中で鳴ってから何秒たっているか。"""
    if t >= d['wake'] - RT: return sec + (t - d['wake'])
    k = max(0, (t - d['t0']) / (d['wake'] - RT - d['t0'])); k = k * k * (3 - 2 * k)
    return .5 + k * (sec - RT - .5)

def clip(i):
    d = T['days'][i]; name = names[i]; log = json.load(open(src / f'{name}.json')); sec = log['elapsed']
    z, total = zero(src / f'{name}.mp4'); tmp = out / name; tmp.mkdir(parents=True)
    a, b = int(d['t0'] * FPS), int(np.ceil(d['end'] * FPS)) + 1; el = [elapsed_at(f / FPS, d, sec) for f in range(a, b)]
    want = [min(int(round((z + e) * FPS)), int(total * FPS) - 1) for e in el]; use = sorted(set(want)); idx = {n: k + 1 for k, n in enumerate(use)}
    sel = '+'.join(f'eq(n,{n})' for n in use); script = tmp / 'sel.txt'; script.write_text(f"select='{sel}'")
    subprocess.run([FF, '-v', 'error', '-i', str(src / f'{name}.mp4'), '-filter_script:v', str(script), '-fps_mode', 'vfr', '-q:v', '2', str(tmp / '%04d.jpg')], check=True); script.unlink()
    assert len(list(tmp.glob('*.jpg'))) == len(use), name
    return dict(name=name, first=a, img=[idx[n] for n in want], el=[round(e, 2) for e in el], sec=round(sec, 2), ending=log['ending'],
                taps=[dict(t=round(d['wake'] + (q[0] - sec), 3), x=q[1], y=q[2]) for q in log['taps'] if q[0] > sec - RT])

shutil.rmtree(out, ignore_errors=True)
with ThreadPoolExecutor(4) as ex: days = list(ex.map(clip, range(7)))
for d, c in zip(T['days'], days):
    r = 0 if c['sec'] >= 90 else 1 if c['sec'] >= 45 else 2 if c['sec'] >= 20 else 3
    assert c['ending'] == f"{d['story']}_{d['rank']}" and r == d['rank'], (d['day'], c)
    if d['rank']: assert int(c['sec']) == d['sec'], f"{d['day']}: 録画は{int(c['sec'])}秒、台本は{d['sec']}秒"
json.dump(dict(days=days), open(here / 'frames.json', 'w')); (here / 'frames.js').write_text('const FOOTAGE=' + json.dumps(dict(days=days)))
print(sum(len(set(c['img'])) for c in days), 'コマ', [c['sec'] for c in days])
