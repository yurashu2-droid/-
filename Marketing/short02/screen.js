// アプリの「鳴っている画面」の再現。寸法・色・文字・動きは Mezame/Views の RingFlowView / RingArt と同じ（iPhone 17、402×874pt）。
// 結末の画面は本物のスクリーンショット（results/）。背景と漢字だけ、出てくる動きをつけるために描き直す。
const SW_=402,SH_=874,PIC=492,AK=402/390,AY=y=>510.6-(480-y)*AK,AX=x=>x*AK;
const CRACKS=[[[196,390],[186,412],[204,428],[190,462]],[[186,412],[158,426],[150,454]],[[204,428],[240,432],[256,458]],[[158,426],[118,422],[96,440]],[[240,432],[276,424],[304,440]]];
const TORN=[[0,.7],[.154,.1],[.246,.9],[.385,0],[.549,1],[.692,.1],[.846,.9],[1,.2]],KANJI=['','一','二','三','四','五','六','七','八','九'],LTAG={isekai:108,dark:164.5,hero:122};
const kan=n=>(n<10?'':(n<20?'':KANJI[n/10|0])+'十')+KANJI[n%10];
/** 動画の時刻 → 鳴ってからの秒、その逆 */
const at=(D,t,[a,b]=[0,1])=>{const s=D.segs;let i=0;while(i<s.length-2&&t>=s[i+1][a])i++;const p=s[i],q=s[i+1];return q[a]==p[a]?q[b]:p[b]+(t-p[a])/(q[a]-p[a])*(q[b]-p[b])};
function tinted(name,col){const k=name+col;if(!IM[k]){const c=document.createElement('canvas'),im=IM[name],x=c.getContext('2d');c.width=im.width;c.height=im.height;x.drawImage(im,0,0);x.globalCompositeOperation='source-in';x.fillStyle=col;x.fillRect(0,0,c.width,c.height);IM[k]=c}return IM[k]}
/** ルビつきの言葉。ルビは言葉の幅いっぱいに広げる */
function ruby(s,r,x,y,px,rpx,ry,col){const w=s.length*px;txt(s,x,y,px,col);if(r.length*rpx<w*.95)[...r].forEach((c,i)=>txt(c,x-w/2+(i+.5)*w/r.length,ry,rpx,col,{f:'z'}));else txt(r,x,ry,rpx,col,{f:'z'})}
function sun(x,y,r,rot,n,w,col){g.save();g.translate(x,y);g.rotate(rot);g.fillStyle=col;for(let i=0;i<n;i++){const a=i/n*6.2832;g.beginPath();g.moveTo(0,0);g.lineTo(r*Math.cos(a),r*Math.sin(a));g.lineTo(r*Math.cos(a+w),r*Math.sin(a+w));g.fill()}g.restore()}
const disc=(x,y,r,c)=>{g.fillStyle=c;g.beginPath();g.arc(x,y,r,0,7);g.fill()};
const pic=(n,x,y,w,h)=>g.drawImage(IM[n],AX(x)-w*AK/2,AY(y)-h*AK/2,w*AK,h*AK);
function rows(s){s=`「${s}」`;if(s.length<=14)return[s];const c=[...s],P='、。！？ …';let best=-1;for(let i=0;i<c.length-2;i++)if(P.includes(c[i])&&!P.includes(c[i+1])&&(best<0||Math.abs(i-(c.length>>1))<Math.abs(best-(c.length>>1))))best=i;if(best<0)best=c.length>>1;return[c.slice(0,best+1).join('').trim(),c.slice(best+1).join('').trim()]}
/** 画面を横切る帯の言葉 */
function cutIn(s,a,last,q){const o=last?pr(a,0,.14,'power2.out'):a<1.25?pr(a,0,.14,'power2.out'):1-pr(a,1.25,.16,'power2.in'),k=a<1.25||last?pr(a,.08,.28,'back.out(1.6)'):o,h=last?300:176,op=cl(a<1.25||last?pr(a,.08,.14):o);
  g.save();g.translate(SW_/2,SH_/2);g.rotate(-7*Math.PI/180);box(-SW_*.65,-h/2*o,SW_*1.3,h*o,BK);if(o>.02)box(-SW_*.65,(-h/2+12)*o,SW_*1.3,(h-24)*o,q.c);
  txt(s,last?0:SW_*(1-k),0,last?190:96,BO,{st:last?24:16,max:SW_-36,k:last?lerp(2.4,1,k):1,a:op});g.restore()}
function ringing(D,t){
  const C=T.stories[D.story],e=Math.max(0,at(D,t)),dt=t-D.t0,late=e>=C.zones[2],stage=C.zones.filter(z=>e>=z).length,q=late?P.late:P[D.story],light=D.story=='isekai'&&!late,GR=light?BO:BK,INK=light?BK:BO,FT=light?'#6b6675':'#9a94a8';
  const hits=D.hits.filter(h=>e>=h[0]).length,seal=D.story=='hero',goal=D.hits.length,done=hits>=goal,prog=seal?Math.min(1,hits*.085):hits/goal,doneT=D.wake-.9;
  // 早送りの間は拍が見えないほど速いので、動画の時間で刻む
  const T0=at(D,t+.02)-at(D,t-.02),per=D.story=='dark'?1.2:.9,b=done?0:T0>.1?dt*2.4:e/per,ph=done?.999:b-Math.floor(b),sw=ph>.5?((ph-.5)/.5)**2.4:Math.max(0,1-ph/.2);
  box(0,0,SW_,SH_,GR);g.save();g.beginPath();g.rect(0,0,SW_,PIC);g.clip();
  const DISC=(x,y,w,n)=>{disc(AX(x),AY(y),w/2*AK,q.c);g.save();g.beginPath();g.arc(AX(x),AY(y),w/2*AK,0,7);g.clip();sun(AX(x),AY(y),w*AK,dt/160*6.2832+.3,26,.09,q.d);g.restore()};
  if(seal){box(0,0,SW_,PIC,q.c);sun(SW_/2,PIC/2,700,dt/200*6.2832,22,.09,q.d);disc(AX(195),AY(318),118*AK,BO);pic('ring_hero',195,240,390,480);
    let L=CRACKS.map(l=>l.slice(1).reduce((s,p,i)=>s+Math.hypot(p[0]-l[i][0],p[1]-l[i][1]),0)),left=L.reduce((a,c)=>a+c)*(.15+.85*prog);g.strokeStyle=q.c;g.lineWidth=(5+4*prog)*AK;g.lineCap=g.lineJoin='round';
    CRACKS.forEach((l,i)=>{if(left<=0)return;g.setLineDash([Math.min(left,L[i])*AK,9999]);g.beginPath();l.forEach(([x,y],j)=>g[j?'lineTo':'moveTo'](AX(x),AY(y)));g.stroke();left-=L[i]});g.setLineDash([]);
    if(!done){const p=D.hits[hits],o=D.hits[Math.max(0,hits-1)],k=hits?pr(e,o[0],.2,'back.out(1.4)'):1,x=AX(lerp(o[1],p[1],k)*390),y=AY(lerp(o[2],p[2],k)*480);g.globalAlpha=.35;disc(x,y,44*AK*(1+.12*Math.sin(dt/.9*6.2832)),q.c);g.globalAlpha=1;for(const[c,w]of[[BK,9],[q.c,5]]){g.strokeStyle=c;g.lineWidth=w*AK;g.beginPath();g.arc(x,y,25*AK,0,7);g.stroke()}disc(x,y,10*AK,BO)}
  }else if(D.story=='dark'){DISC(196,318,344);disc(AX(196),AY(318),112*AK,q.c);pic('ring_dark',195,240,390,480);
    g.save();g.translate(AX(297-34*sw),AY(404-20*sw));g.rotate((8-10*sw)*Math.PI/180);const k=(.86+.42*sw)*AK;g.drawImage(IM.ring_dark_fist,-100*k,-120*k,200*k,240*k);g.restore();
    g.globalAlpha=ph;g.strokeStyle=BO;g.lineWidth=5*AK;g.beginPath();g.arc(AX(284),AY(392),(75+75*(1-ph))*AK,0,7);g.stroke();g.globalAlpha=1
  }else{if(late)DISC(195,326,352);else{disc(AX(195),AY(326),176*AK,q.c);g.save();g.translate(AX(195),AY(326));g.rotate(dt/240*6.2832);g.drawImage(IM.circle_isekai,-179*AK,-179*AK,358*AK,358*AK);g.restore()}
    pic('ring_isekai',195,240,390,480);g.lineJoin='round';for(const[c,w]of[[GR,15],[INK,6]]){g.strokeStyle=c;g.lineWidth=w*AK;g.beginPath();g.moveTo(-20,AY(432));for(let i=-1;i<3;i++){const x=195+(i-ph)*230;for(const[d,y]of[[-46,432],[-34,404],[-18,466],[-2,392],[14,462],[28,418],[38,432]])g.lineTo(AX(x+d),AY(y))}g.lineTo(430,AY(432));g.stroke()}
    const h=(s,c)=>{g.save();g.translate(AX(195),AY(432));g.scale(s,s);g.fillStyle=c;g.beginPath();g.moveTo(0,15);g.bezierCurveTo(-7,9,-19,2,-19,-7);g.bezierCurveTo(-19,-17,-5,-19,0,-9);g.bezierCurveTo(5,-19,19,-17,19,-7);g.bezierCurveTo(19,2,7,9,0,15);g.fill();g.restore()},k=(1+.35*sw)*AK;h(1.32*k,INK);h(.98*k,q.c)}
  const burn=cl((e-C.zones[2]+12)/12);if(burn>0&&!late){const h=260*AK*burn;g.drawImage(IM.flames,0,PIC-h,SW_,h)}
  g.restore();g.fillStyle=GR;g.beginPath();g.moveTo(0,PIC+4);TORN.forEach(([x,y])=>g.lineTo(x*SW_,PIC-20+y*22));g.lineTo(SW_,PIC+4);g.fill();
  // 時計・秒・字幕
  const HK=seal?q.on:INK,HL=seal?q.c:GR,min=30+Math.floor(e/60);
  txt(`6:${min}`,19,91,70,HK,{f:'c',al:'left',st:8,sc:HL});txt('鳴ってから',382,70.5,13.5,HK,{f:'z',al:'right'});txt(`${Math.floor(e)}秒`,382,96,31,HK,{f:'z',al:'right'});
  const cue=[...C.cues].reverse().find(c=>c[0]<=e+.05);
  if(cue){const r=rows(cue[1]),wide=Math.max(...r.map((s,i)=>s.length+Math.min(i,1))),z=Math.min(r.length==1?38:30,360/wide);r.forEach((s,i)=>txt(s,20-z*.45+i*z,125.6+(i+.5)*z*1.25,z,HK,{al:'left',st:10,sc:HL}))}
  // 運命・四つの封印・叩く釦
  const fate=late?C.late:[`あと${kan(Math.ceil(C.zones[stage]-e))}秒で、`,C.fates[stage]];fate.forEach((s,i)=>txt(s,SW_/2,518+i*52,43,INK,{max:362}));
  box(20,604,362,2,INK);box(20,690,362,2,INK);
  C.marks.forEach((m,i)=>{const now=i==stage,gone=i<stage,x=20+90.5*i,c=now?q.on:gone?FT:INK;if(now)box(x,606,90.5,84,q.c);g.drawImage(tinted(gone?'icon_broken':i==3?'icon_'+D.story:'icon_link',c),x+14.25,617,62,26);txt('★'.repeat(3-i)+(i<3?' ':'')+m,x+45.25,653,13.5,c,{f:'z',max:86});txt(gone?'断たれた':i<3?C.zones[i]+'秒まで':'寝坊',x+45.25,670.5,12.5,c,{f:'z',max:86})});
  const press=hits%2&&!done?.985:1;g.save();g.translate(201,748);g.scale(press,press);g.translate(-201,-748);box(20,704,362,88,INK);const z=C.strike.length>5?34:38,sz=C.strike.length*z,rem=seal?`あと${Math.ceil((1-prog)*10-1e-6)}割`:`あと${goal-hits}回`;g.font=fnt(17,'z');const rw=g.measureText(rem).width,x0=201-(sz+16+rw)/2;
  ruby(C.strike,C.strikeHint,x0+sz/2,758,z,13.5,723,GR);txt(rem,x0+sz+16,748,17,GR,{f:'z',al:'left'});const part=181*(seal?prog:ph**1.6);box(20,783,part,9,q.c);box(382-part,783,part,9,q.c);g.restore();
  if(hits){const a=e-D.hits[hits-1][0],w=seal?`×${hits}`:D.story=='dark'?'ピッタリ！':'トクン',k=pr(a,0,.12,'power2.out');txt(w,386-w.length*(seal?11:13),700,26,q.on,{st:12,sc:q.c,rot:-.105,k:lerp(1.7,1,k),a:cl(k*2)})}
  ruby(C.snooze,'5分だけ寝る（あと3回）',201,827,18,12.5,805,INK);
  // 帯の言葉
  const T1=stage?at(D,C.zones[stage-1],[1,0]):D.t0,a=t-T1;if(done||t>=doneT)cutIn(C.awake,t-doneT,true,q);else if(a>=0&&a<1.41)cutIn(C.calls[stage],a,false,q)}
function ended(D,t){const w=t-D.wake,id=`${D.story}_${D.rank}`,im=IM['res_'+D.clip],pop=w<.7,y0=pop?522:0;g.drawImage(im,0,y0*2,804,1748-y0*2,0,y0,SW_,SH_-y0);
  if(pop){const k=pr(w,.25,.4,'back.out(1)'),bottom=522;g.save();g.beginPath();g.rect(0,0,SW_,bottom);g.clip();box(0,0,SW_,40,D.rank?P[D.story].c:BO);g.drawImage(IM[`end_${id}_back`],0,bottom-536,SW_,536);
    if(w>.25){g.globalAlpha=cl(k*2);const s=lerp(2.2,1,k);g.translate(201,bottom-268);g.scale(s,s);g.drawImage(IM['end_'+id],-201,-268,402,536)}g.restore();
    const c=(x,y,v,h)=>g.drawImage(im,x*2,y*2,v*2,h*2,x,y,v,h);c(20,68,LTAG[D.story]-20,27.5);D.rank?c(294,68,88,27.5):c(336,68,46,27.5)}}
/** 端末の画面ぜんぶ。x, y, 幅 */
function screen(D,t,x,y,w){g.save();g.translate(x,y);g.scale(w/SW_,w/SW_);const e=t-D.wake;
  if(e<.25)ringing(D,Math.min(t,D.wake));if(e>=0){g.save();g.globalAlpha=pr(e,0,.25,'power2.out');ended(D,t);g.restore()}
  g.fillStyle='#000';rr(138.5,14,125,37,18.5);g.fill();g.restore()}
const NEED=['ring_hero','ring_dark','ring_dark_fist','ring_isekai','circle_isekai','flames','icon_link','icon_broken','icon_hero','icon_dark','icon_isekai'];
