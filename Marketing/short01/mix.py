import sys, json, numpy as np
import os; from pathlib import Path; os.environ.setdefault('USERPROFILE',''); sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'Tools'))
import make_audio as A
SR=A.SR
def voice(k,fx,speed=1.0):
    x=A.load(A.VOICE/f'{k}.mp3'); e=np.abs(x); i=np.where(e>.02*e.max())[0]; x=x[max(0,i[0]-300):i[-1]+1500]
    spoken=len(x)/SR/speed/(.8 if fx=='dark' else 1)
    return A.voice_fx(A.resample(x,speed) if speed!=1 else x,fx), spoken
tl=[]; t=0; tr=A.Track(26)
def say(k,fx,at,who,text,gain=1.0,speed=1.0,alarm=None):
    c,d=voice(k,fx,speed); tr.add(at,c,gain); tl.append(dict(k=k,t=round(at,3),d=round(d,3),who=who,text=text,alarm=alarm)); return at+d
# --- 1: 6:30
for b in (0,.17,.34, .95,1.12,1.29): tr.add(b,A.s_beep(.12,1000),.55)
end=say('dark_cue_00','dark',1.05,'闇の声','……このまま、眠っていろ。',.95,1.12,2.0)
hits=[]
def hit(at,g=1.0,big=False):
    hits.append(dict(t=round(at,3),big=big)); tr.add(at,A.s_impact(1.4 if big else .5),1.05*g); tr.add(at+.01,A.s_crack(),.75*g); tr.add(max(0,at-.16),A.s_whoosh(.32),.35)
# --- 2: 殴る
v2=end+.12; hit(v2,1.0); e=say('dark_cue_03','near',v2+.10,'幼馴染','目ぇ覚ませよ！',1.25,1,20.0); hit(e+.02)
v3=e+.32; e=say('dark_cue_05','near',v3,'幼馴染','うるせえ！ そいつを返せ！',1.2,1.04,31.0); hit(v3+.62); hit(e+.0)
v4=e+.30; e=say('dark_cue_06','near',v4,'幼馴染','お前、そんな奴じゃなかっただろ！',1.2,1.06,36.0); hit(e+.02)
v5=e+.42; e=say('dark_cue_10','near',v5,'幼馴染','戻ってこい！！',1.35,1,65.0); sh=e+.04; hit(sh,1.2,True); tr.add(sh,A.s_shatter(),1.0)
# --- 3: 結末
c0=sh+1.35; step=.98; cards=[round(c0+i*step,3) for i in range(4)]
for i,c in enumerate(cards): tr.add(c,A.s_drum(1.1),.9); tr.add(c,A.s_bell([1320,990,660,220][i],1.6,.6),.35)
tr.add(cards[3],A.s_impact(1.2),.7); tr.add(cards[3]-.6,A.s_whoosh(.9),.35)
e=say('dark_0_01','dark',cards[3]+.35,'闇の声','さあ、始めようか。新しい夜を。',1.0,1.15)
logo=e+.35; tr.add(logo,A.s_bell(880,3.5,.5),.5); tr.add(logo+.05,A.s_sparkle(),.22)
e2=say('dark_3_01','soft',logo+.75,'幼馴染','心配して損した。……おかえり。',1.25)
D=round(e2+1.3,2)
# 下地: 低音・鼓動・太鼓
n=int(D*SR); bed=np.zeros(n+SR)
def put(at,x,g): i=int(at*SR); x=x[:max(0,len(bed)-i)]; bed[i:i+len(x)]+=x*g
put(0,A.s_drone(sh+.6,41,380),.8)
k=.2
while k<sh-.2: put(k,A.s_heart(),.5); k+=.92 if k<v2 else .62
k=v2
while k<sh-.7: put(k,A.s_drum(),.42); put(k+.31,A.s_drum(),.2); k+=.62
put(sh-1.9,A.s_swell(1.9,55),.5)
put(sh+.5,A.s_drone(logo-sh+.6,55,300),.7); put(logo-.2,A.s_pad(D-logo+.2,220),1.3)
x=tr.x[:n]+bed[:n]; x*=np.minimum(1,(n-np.arange(n))/(.9*SR)); x=A.master(x); A.write('audio.wav',x)
json.dump(dict(D=D,voices=tl,hits=hits,shatter=round(sh,3),cards=cards,step=step,logo=round(logo,3),fist=round(v2,3)),open('timeline.json','w'),ensure_ascii=False,indent=1)
print(open('timeline.json').read())
