"""ショート動画2本目「1週間の目覚め」の音声とタイミング（timeline.json）を作る。"""
import json, os, sys
from pathlib import Path
import numpy as np
os.environ.setdefault('USERPROFILE', '')
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'Tools'))
import make_audio as A
SR = A.SR

def tight(x, gap=.24):
    """セリフの中の間を gap 秒までに詰める。"""
    w = int(.02 * SR); e = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, 'same')); on = np.where(e > .03 * e.max())[0]
    cut = np.where(np.diff(on) > .12 * SR)[0]; s = np.r_[on[0], on[cut + 1]]; z = np.r_[on[cut], on[-1]]; out = []
    for i, (a, b) in enumerate(zip(s, z)):
        c = x[max(0, a - int(.03 * SR)):b + int(.05 * SR)].copy(); f = int(.008 * SR); c[:f] *= np.linspace(0, 1, f); c[-f:] *= np.linspace(1, 0, f); out.append(c)
        if i + 1 < len(s): out.append(np.zeros(max(0, int(min((s[i + 1] - b) / SR, gap) * SR) - int(.08 * SR))))
    return np.concatenate(out)

tr = A.Track(75); T = dict(days=[], hits=[])
def say(k, fx, at, who, text, gain=1.0, speed=1.0, gap=.24):
    if fx == 'crowd': c = A.crowd(k); d = 1.5 if k == 'hero_2_01' else 2.1
    else:
        x = tight(A.load(A.VOICE / f'{k}.mp3'), gap); x = A.resample(x, speed) if speed != 1 else x
        d = len(x) / SR / (.8 if fx == 'dark' else 1); c = A.voice_fx(x, fx)
    tr.add(at, c, gain); T['days'][-1]['lines'].append(dict(t=round(at, 3), d=round(d, 3), who=who, text=text)) if T['days'] else None
    return at + d
def hit(at, k=1.0, crack=True):
    T['hits'].append(dict(t=round(at, 3), k=k, day=len(T['days']) - 1)); tr.add(at, A.s_impact(.5 * k), .95 * k); tr.add(max(0, at - .16), A.s_whoosh(.32), .35)
    if crack: tr.add(at + .01, A.s_crack(), .6)
def bed(clip, at, dur, g, skip=6.0, a=.12, r=.25):
    x = clip[int(skip * SR):int((skip + dur) * SR)].copy(); t = np.arange(len(x)) / SR
    tr.add(at, x * np.minimum(1, t / a) * np.clip((dur - t) / r, 0, 1), g)
def day(name, story, kanji, title, rank, sec, at):
    T['days'].append(dict(day=name, story=story, kanji=kanji, title=title, rank=rank, sec=sec, t0=round(at, 3), lines=[]))
    tr.add(max(0, at - .14), A.s_whoosh(.3), .3)
    for b in (0, .13, .26): tr.add(at + b, A.s_beep(.09, 1000), .5)
def wake(at):
    d = T['days'][-1]; d['wake'] = round(at, 3); r = d['rank']
    tr.add(at, A.s_drum(1.1), .9); tr.add(at, A.s_bell([220, 660, 990, 1320][r], 1.8, .6), .42); tr.add(at + .62, A.s_drop(), .5)
def close(at): T['days'][-1]['end'] = round(at, 3); return at

# --- つかみ: 4つの物語の絵を切り替えてから題名
T['cuts'] = [0, .42, .84, 1.26]; T['title'] = 1.72
for i, c in enumerate(T['cuts']): tr.add(c, A.s_drum(1.1), .95); tr.add(c, A.s_bell([1320, 220, 990, 660][i], 1.2, .6), .3)
tr.add(.84, A.s_clash(), .35); tr.add(T['title'] - .3, A.s_whoosh(.5), .35); tr.add(T['title'], A.s_impact(.8), .8); tr.add(T['title'], A.s_bell(880, 2.4, .5), .4)
for i in range(7): tr.add(T['title'] + .35 + i * .07, A.s_tick(), .7)
bed(A.s_drone(12, 55, 400), 0, 3.5, .7)
M, D_, H = '女神', '幼馴染', '巫女'
t = 3.15
# 月: 女神より先に
day('月', 'isekai', '光', '女神より先に', 3, 14, t); tr.add(t + .4, A.s_flatline(.9), .35); a = t + .75
e = say('isekai_cue_00', 'halo', a, M, '……聞こえますか。', 1.0, 1.08); w = e + .08; wake(w); tr.add(w, A.s_sparkle(), .4)
e = say('isekai_3_00', 'halo', w + .22, M, 'えっ、もう起きたんですか！？\nまだ説明の途中……', 1.1, 1.06); bed(A.s_pad(24, 220), t, e + .4 - t, 1.5); t = close(e + .42)
# 火: 拳の味
day('火', 'dark', '拳', '拳の味', 2, 24, t); hit(t + .5); e = say('dark_cue_03', 'near', t + .6, D_, '目ぇ覚ませよ！', 1.3); w = e + .12; hit(w, 1.3); wake(w)
e = say('dark_2_00', 'near', w + .42, D_, '痛ってぇ……\nお前、石頭かよ。', 1.15); bed(A.s_drone(20, 41, 380), t, e + .3 - t, 1.0); t = close(e + .38)
# 水: 名を呼ぶ声
day('水', 'hero', '名', '名を呼ぶ声', 2, 34, t); e = say('hero_cue_04', 'crowd', t + .4, '民衆', '英雄よ！ 英雄よ！', 1.0); w = e + .1; wake(w); tr.add(w, A.s_clash(), .4)
e = say('hero_2_00', 'near', w + .25, '老将', '聞こえるか、皆の者！\n英雄が、目を覚まされたぞ！', 1.1, 1.06, .18); c = say('hero_2_01', 'crowd', e - .05, '民衆', 'うおおおお！', 1.15)
k = t
while k < c: tr.add(k, A.s_drum(), .5); tr.add(k + .375, A.s_drum(), .22); k += .75
bed(A.s_murmur(20), t, c - t, .35); t = close(c - .1)
# 木: 村人A
day('木', 'isekai', '村', '村人A', 1, 66, t); e = say('isekai_cue_08', 'halo', t + .35, M, '起きてくださーい！\n転生の時間ですよー！', 1.05, 1.14, .16); w = e + .1; wake(w); tr.add(w + .05, A.s_wobble(), .35)
e = say('isekai_1_01', 'halo', w + .3, M, 'とりあえず、村人からどうぞ。\nがんばれば、なんとかなります。', 1.05, 1.12, .18); bed(A.s_pad(24, 196), t, e + .3 - t, 1.4); t = close(e + .4)
# 金: 最後の砦
day('金', 'hero', '砦', '最後の砦', 1, 78, t); hit(t + .3, 1.1); e = say('hero_cue_08', 'near', t + .45, '老将', '巫女様、お逃げください！', 1.15); hit(e - .1, .8, False); w = e + .16; hit(w, 1.2); wake(w)
e = say('hero_1_00', 'cave', w + .4, H, '……間に合った。', 1.2); e = say('hero_1_01', 'cave', e + .25, H, 'さあ、剣を。\nここが、最後の砦です。', 1.15, 1.06, .2)
k = t
while k < e: tr.add(k, A.s_drum(), .62); tr.add(k + .28, A.s_drum(), .3); k += .56
for q in (.9, 1.7, 3.6, 4.9): tr.add(t + q, A.s_clash(), .3)
bed(A.s_drone(20, 49, 500), t, e + .3 - t, .9); t = close(e + .4)
# 土: スライム
day('土', 'isekai', '粘', 'スライム', 0, 91, t); a = t + .3; e = say('isekai_cue_10', 'halo', a, M, '十、九、八、七、六……', 1.05, 1.0, .33); k = a
while k < e: tr.add(k, A.s_tick(), .9); k += .33
w = e + .3; wake(w); e = say('isekai_0_00', 'halo', w + .15, M, '時間切れです。', 1.1); T['slime'] = round(e + .12, 3); tr.add(T['slime'], A.s_wobble(), .8)
e = say('isekai_0_01', 'halo', e + .3, M, '……スライムからどうぞ。\nぷるぷる、がんばって。', 1.1, 1.0, .26); tr.add(e - .9, A.s_wobble(), .4); bed(A.s_pad(24, 208), t, w - t, 1.4, r=.05); bed(A.s_pad(24, 175), w, e + .3 - w, 1.2); t = close(e + .34)
# 日: 新しい魔王
day('日', 'dark', '魔', '新しい魔王', 0, 91, t); e = say('dark_cue_11', 'near', t + .55, D_, '頼む……起きてくれ……！', 1.2); e = say('dark_cue_12', 'dark', e + .3, '闇の声', '……眠れ。永遠に。', 1.0, 1.12); T['black'] = round(e + .05, 3)
bed(A.s_drone(20, 41, 380), t, e - t + .1, 1.1); k = t + .2
while k < e: tr.add(k, A.s_heart(), .6); k += .8
tr.add(e + .3, A.s_heart(.7), .5); w = e + 1.0; hit(w, 1.6); wake(w); tr.add(w - .75, A.s_swell(.8, 44), .5)
e = say('dark_0_01', 'dark', w + .5, '闇の声', 'さあ、始めようか。\n新しい夜を。', 1.05, 1.12); bed(A.s_drone(20, 37, 300), w, e + .5 - w, 1.2); t = close(e + .42)
# --- 締め
T['grid'] = round(t, 3)
for i in range(12): tr.add(t + .25 + i * .07, A.s_tick() if i % 4 else A.s_drop(), .55)
T['logo'] = round(t + 2.2, 3); tr.add(T['logo'], A.s_bell(880, 3.5, .5), .5); tr.add(T['logo'], A.s_sparkle(), .22); T['last'] = dict(t=round(T['logo'] + .7, 3), who=D_, text='心配して損した。……おかえり。')
x = tight(A.load(A.VOICE / 'dark_3_01.mp3')); tr.add(T['last']['t'], A.voice_fx(x, 'soft'), 1.3); T['D'] = round(T['last']['t'] + len(x) / SR + .95, 2)
bed(A.s_pad(24, 220), T['grid'], T['D'] - T['grid'], 1.6, a=.8, r=1.0)
n = int(T['D'] * SR); y = tr.x[:n] * np.minimum(1, (n - np.arange(n)) / (.7 * SR)); A.write('audio.wav', A.master(y))
json.dump(T, open('timeline.json', 'w'), ensure_ascii=False, indent=1)
for d in T['days']: print(d['day'], d['kanji'], d['t0'], 'wake', d['wake'], 'end', d['end'], round(d['end'] - d['t0'], 1), 's')
print('grid', T['grid'], 'logo', T['logo'], 'D', T['D'])
