import {createRequire} from 'module';import {spawn} from 'child_process';import {readFileSync,writeFileSync,mkdirSync} from 'fs';
const {chromium}=createRequire(import.meta.url)('playwright');
const T=JSON.parse(readFileSync('timeline.json'));writeFileSync('timeline.js','const TIMELINE='+JSON.stringify(T));
const mode=process.argv[2];const b=await chromium.launch({args:['--allow-file-access-from-files']});
const open=async()=>{const p=await b.newPage({viewport:{width:1080,height:1920}});p.on('pageerror',e=>console.error('ERR',e.message));await p.goto('file://'+process.cwd()+'/video.html');await p.waitForFunction(()=>window.__ready,null,{timeout:60000});return p};
const shot=(p,t,q=.95)=>p.evaluate(async([t,q])=>{await draw(t);return document.getElementById('c').toDataURL('image/jpeg',q).split(',')[1]},[t,q]).then(s=>Buffer.from(s,'base64'));
if(mode=='preview'){mkdirSync('prev',{recursive:true});const p=await open();for(const t of process.argv[3].split(','))writeFileSync(`prev/t${(+t).toFixed(2).padStart(5,'0')}.jpg`,await shot(p,+t,.9))}
else{const fps=30,N=Math.round(T.D*fps),J=4,t0=Date.now();await Promise.all([...Array(J)].map(async(_,j)=>{const p=await open(),a=Math.floor(N*j/J),z=Math.floor(N*(j+1)/J);const f=spawn('ffmpeg',['-y','-loglevel','error','-f','image2pipe','-c:v','mjpeg','-framerate',fps,'-i','-','-c:v','libx264','-preset','fast','-crf','17','-pix_fmt','yuv420p',`seg${j}.mp4`],{stdio:['pipe','inherit','inherit']});
  for(let i=a;i<z;i++)if(!f.stdin.write(await shot(p,i/fps)))await new Promise(r=>f.stdin.once('drain',r));f.stdin.end();await new Promise(r=>f.on('close',r))}));console.log(N,'frames',((Date.now()-t0)/1000).toFixed(0)+'s')}
await b.close();
