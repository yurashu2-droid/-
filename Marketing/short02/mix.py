"""ショート動画2本目「1週間の目覚め」の音声とタイミング（timeline.json）を作る。

画面は screen.js がこのタイミングどおりに描く。セリフの間と目覚める直前は実際の速さ、それ以外は早送り。
segs は [動画の秒, 鳴ってからの秒] の折れ線、hits は叩く時刻（鳴ってからの秒）。
目覚める秒は、最後の一打（0.9秒前）が拍に乗るように選ぶ（拳は1.2秒、鼓動は0.9秒ごと）。
"""
import json, os, sys
from pathlib import Path
import numpy as np
os.environ.setdefault('USERPROFILE', '')
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'Tools'))
import make_audio as A
SR = A.SR; RT = 1.45; FF = .3; SLAM = .9  # アプリは条件達成の0.9秒後に結末へ切り替わる

def tight(x, gap=.24, part=slice(None)):
    """セリフの中の間を gap 秒までに詰める。part で区切りの一部だけを使う。"""
    w = int(.02 * SR); e = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, 'same')); on = np.where(e > .03 * e.max())[0]
    cut = np.where(np.diff(on) > .12 * SR)[0]; s = np.r_[on[0], on[cut + 1]][part]; z = np.r_[on[cut], on[-1]][part]; out = []
    for i, (a, b) in enumerate(zip(s, z)):
        c = x[max(0, a - int(.03 * SR)):b + int(.05 * SR)].copy(); f = int(.008 * SR); c[:f] *= np.linspace(0, 1, f); c[-f:] *= np.linspace(1, 0, f); out.append(c)
        if i + 1 < len(s): out.append(np.zeros(max(0, int(min((s[i + 1] - b) / SR, gap) * SR) - int(.08 * SR))))
    return np.concatenate(out)

BOOK = json.load(open(Path(__file__).resolve().parents[2] / 'Mezame/Resources/scenarios.json'))['scenarios']  # 画面の言葉はアプリのものをそのまま使う
STORIES = {b['id']: {k: b[k] for k in ('zones', 'fates', 'late', 'marks', 'calls', 'awake', 'strike', 'strikeHint', 'snooze')} | dict(cues=[[c['t'], c['text']] for c in b['cues']]) for b in BOOK}
tr = A.Track(80); T = dict(days=[], hits=[], stories=STORIES)
def say(k, fx, at, gain=1.0, speed=1.0, gap=.24, part=slice(None), dur=None):
    """セリフを置き、終わる時刻を返す。"""
    if fx == 'crowd': c = A.crowd(k); d = dur or len(c) / SR
    else:
        x = tight(A.load(A.VOICE / f'{k}.mp3'), gap, part); x = A.resample(x, speed) if speed != 1 else x
        d = len(x) / SR / (.8 if fx == 'dark' else 1); c = A.voice_fx(x, fx)
    tr.add(at, c, gain); return at + d
def hit(at, k=1.0): T['hits'].append([round(at, 3), k]); tr.add(at, A.s_impact(.5 * k), .95 * k); tr.add(max(0, at - .16), A.s_whoosh(.32), .35)
def bed(clip, at, dur, g, skip=6.0, a=.12, r=.25):
    x = clip[int(skip * SR):int((skip + dur) * SR)].copy(); t = np.arange(len(x)) / SR
    tr.add(at, x * np.minimum(1, t / a) * np.clip((dur - t) / r, 0, 1), g)

CRACKS = [(196, 408), (152, 428), (244, 430), (112, 440), (284, 440), (195, 350), (92, 317), (306, 285)]  # MiniGame.swift と同じ
def hits_for(story, sec):
    """叩く時刻（鳴ってからの秒）。英雄の封印は、光るヒビの場所つき"""
    if story != 'hero': return [[round(sec - SLAM - (4 - k) * dict(dark=1.2, isekai=.9)[story], 3)] for k in range(5)]
    return [[round(sec - SLAM - (11 - k) * .29, 3), CRACKS[c][0] / 390, CRACKS[c][1] / 480] for k, c in enumerate([5, 0, 7, 1, 2, 6, 4, 5, 3, 7, 0, 2])]

class Day:
    def __init__(s, name, clip, story, kanji, rank, sec, at, intro=.6):
        s.sec = sec; s.story = story; s.t0 = at; s.segs = [[at, 0], [at + intro, intro]]
        s.d = dict(day=name, clip=clip, story=story, kanji=kanji, rank=rank, sec=int(sec), t0=round(at, 3), hits=hits_for(story, sec)); T['days'].append(s.d)
        tr.add(max(0, at - .14), A.s_whoosh(.3), .3)
        for b in (0, .13, .26): tr.add(at + b, A.s_beep(.09, 1000), .5)
    now = property(lambda s: s.segs[-1][0])
    def skip(s, app, ff=FF):
        """早送りして、鳴ってから app 秒のところへ。"""
        t, a = s.segs[-1]; tr.add(t - .05, A.s_whoosh(ff + .15), .3)
        for z in (20, 45, 90):  # 鎖が断たれる音
            if a < z <= app: tr.add(t + ff * (z - a) / (app - a), A.s_crack(), .28)
        s.segs.append([t + ff, app]); return t + ff
    def real(s, until):
        """動画の until 秒まで、実際の速さで進める。"""
        t, a = s.segs[-1]; s.segs.append([until, a + until - t])
    def wake(s, rt=RT):
        """目覚める瞬間まで進める。最後の一打で「覚醒」が出て、0.9秒後に結末。"""
        if s.segs[-1][1] < s.sec - rt - .3: s.skip(s.sec - rt, .22)
        t, a = s.segs[-1]; w = t + s.sec - a; s.segs.append([w, s.sec]); s.w = w; r = s.d['rank']; s.d['wake'] = round(w, 3)
        hit(w - SLAM, 1.3 if r else 1.5); tr.add(w - SLAM, A.s_drum(1.1), .9)
        tr.add(w + .2, A.s_bell([220, 660, 990, 1320][r], 1.8, .6), .42); tr.add(w + .2, A.s_impact(.45), .7); tr.add(w + .75, A.s_drop(), .5); return w
    def close(s, at):
        s.segs.append([at, s.sec + at - s.w]); s.d['segs'] = [[round(p, 3), round(q, 3)] for p, q in s.segs]; s.d['end'] = round(at, 3)
        x, y = zip(*s.segs); last = -9; hits = []
        for q in s.d['hits']:
            v = float(np.interp(q[0], y, x))
            if v - last < .12 or v > s.w - SLAM - .05: continue
            last = v; hits.append([round(v, 3), *(q[1:3] if s.story == 'hero' else [])])
            tr.add(v, dict(dark=lambda: A.s_impact(.32), isekai=A.s_heart, hero=A.s_stone)[s.story](), .6)
        s.d['taps'] = hits; return at

# --- つかみ: 4つの結末の絵を切り替えてから題名
T['cuts'] = [0, .36, .72, 1.08]; T['title'] = 1.46; t = 2.75
for i, c in enumerate(T['cuts']): tr.add(c, A.s_drum(1.1), .95); tr.add(c, A.s_bell([1320, 220, 990, 660][i], 1.2, .6), .3)
tr.add(.72, A.s_clash(), .35); tr.add(T['title'] - .3, A.s_whoosh(.5), .35); tr.add(T['title'], A.s_impact(.8), .8); tr.add(T['title'], A.s_bell(880, 2.4, .5), .4)
for i in range(7): tr.add(T['title'] + .3 + i * .06, A.s_tick(), .7)
bed(A.s_drone(12, 55, 400), 0, t + .1, .7)
# 月: 女神より先に
d = Day('月', 'mon', 'isekai', '光', 3, 14.4, t, .7); tr.add(t + .4, A.s_flatline(.9), .35); a = d.skip(11.4); say('isekai_cue_00', 'halo', a + .1, 1.0, 1.08)
w = d.wake(3.0); tr.add(w - SLAM, A.s_sparkle(), .4); say('isekai_3_00', 'halo', w - .75, 1.1, 1.1, part=slice(0, 2)); e = say('isekai_3_01', 'halo', w + .85, 1.05, 1.08, .1, slice(1, 3))
bed(A.s_pad(24, 220), t, e + .3 - t, 1.5); t = d.close(e + .3)
# 火: 拳の味
d = Day('火', 'tue', 'dark', '拳', 2, 24.9, t); a = d.skip(19.95); hit(a + .08); e = say('dark_cue_03', 'near', a + .12, 1.3); d.real(e + .1); w = d.wake()
e = say('dark_2_00', 'near', w + .35, 1.15, part=slice(0, 1)); e = say('dark_2_01', 'near', e + .3, 1.15); bed(A.s_drone(20, 41, 380), t, e + .3 - t, 1.0); t = d.close(e + .4)
# 水: 名を呼ぶ声
d = Day('水', 'wed', 'hero', '名', 2, 34.2, t, .45); a = d.skip(28.0); e = say('hero_cue_04', 'crowd', a + .05, 1.0, dur=1.9); d.real(e); w = d.wake(); tr.add(w - SLAM, A.s_clash(), .4)
e = say('hero_2_00', 'near', w + .25, 1.1, 1.06, .18, slice(2, 4)); say('hero_2_01', 'crowd', e - .1, 1.1); c = e + .95; k = t
while k < c: tr.add(k, A.s_drum(), .5); tr.add(k + .375, A.s_drum(), .22); k += .75
bed(A.s_murmur(20), t, c - t, .35); t = d.close(c)
# 木: 村人A
d = Day('木', 'thu', 'isekai', '村', 1, 66.6, t, .45); a = d.skip(61.0, .4); e = say('isekai_cue_08', 'halo', a + .05, 1.05, 1.18, .12); d.real(e); w = d.wake(); tr.add(w + .2, A.s_wobble(), .35)
e = say('isekai_1_01', 'halo', w + .35, 1.05, 1.08, .16, slice(0, 2)); bed(A.s_pad(24, 196), t, e + .5 - t, 1.4); t = d.close(e + .55)
# 金: 最後の砦
d = Day('金', 'fri', 'hero', '砦', 1, 78.2, t, .45); a = d.skip(62.0, .4); hit(a, 1.0); e = say('hero_cue_08', 'near', a + .08, 1.15, 1.04); d.real(e); w = d.wake()
e = say('hero_1_01', 'cave', w + .35, 1.15, 1.08, .16); k = t
while k < e: tr.add(k, A.s_drum(), .62); tr.add(k + .28, A.s_drum(), .3); k += .56
for q in (.9, 1.7, 3.6, 4.9): tr.add(t + q, A.s_clash(), .3)
bed(A.s_drone(20, 49, 500), t, e + .3 - t, .9); t = d.close(e + .35)
# 土: スライム。時間切れの瞬間に画面が紫へ変わる
d = Day('土', 'sat', 'isekai', '粘', 0, 91.8, t, .45); a = d.skip(81.0, .4); e = say('isekai_cue_10', 'halo', a + .05, 1.05, 1.0, .2, slice(0, 3)); k = a + .05
while k < e: tr.add(k, A.s_tick(), .9); k += .25
d.real(e); a = d.skip(89.7); z = a + .3; T['violet'] = [round(z, 3)]; tr.add(z, A.s_impact(.5), .8); say('isekai_0_00', 'halo', z + .05, 1.1, 1.05, .1); w = d.wake(9); T['slime'] = round(w + .2, 3); tr.add(w + .2, A.s_wobble(), .8)
e = say('isekai_0_01', 'halo', w + .45, 1.1, 1.02, .2); tr.add(e - .9, A.s_wobble(), .4); bed(A.s_pad(24, 208), t, z - t, 1.4, r=.05); bed(A.s_pad(24, 175), z, e + .3 - z, 1.2); t = d.close(e + .3)
# 日: 新しい魔王
d = Day('日', 'sun', 'dark', '魔', 0, 92.1, t, .45); a = d.skip(78.0, .4); e = say('dark_cue_12', 'dark', a + .05, 1.0, 1.12); d.real(e)
bed(A.s_drone(20, 41, 380), t, e - t + .1, 1.1); k = t + .2
while k < e: tr.add(k, A.s_heart(), .6); k += .8
a = d.skip(89.7); z = a + .3; T['violet'].append(round(z, 3)); hit(z, 1.3); tr.add(z - .7, A.s_swell(.8, 44), .5); w = d.wake(9)
e = say('dark_0_01', 'dark', w + .4, 1.05, 1.12); bed(A.s_drone(20, 37, 300), z, e + .5 - z, 1.2); t = d.close(e + .4)
# --- 締め
T['grid'] = round(t, 3)
for i in range(12): tr.add(t + .2 + i * .06, A.s_tick() if i % 4 else A.s_drop(), .55)
T['logo'] = round(t + 1.7, 3); T['last'] = round(T['logo'] + .6, 3); tr.add(T['logo'], A.s_bell(880, 3.5, .5), .5); tr.add(T['logo'], A.s_sparkle(), .22)
e = say('hero_cue_00', 'cave', T['last'], 1.4, part=slice(1, 2)); hit(T['last'], .8); T['D'] = round(e + 1.1, 2)
bed(A.s_pad(24, 220), T['grid'], T['D'] - T['grid'], 1.6, a=.8, r=1.0)
n = int(T['D'] * SR); y = tr.x[:n] * np.minimum(1, (n - np.arange(n)) / (.6 * SR)); A.write('audio.wav', A.master(y))
json.dump(T, open('timeline.json', 'w'), ensure_ascii=False, indent=1)
for d in T['days']: print(d['day'], d['kanji'], d['t0'], 'wake', d['wake'], 'end', d['end'], round(d['end'] - d['t0'], 1), 's')
print('grid', T['grid'], 'logo', T['logo'], 'D', T['D'])
