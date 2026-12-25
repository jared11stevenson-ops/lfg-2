// node render.js <film> [t1,t2,...] : full film to mp4, or stills at the given times.
const {chromium}=require('playwright'),fs=require('fs'),{spawn}=require('child_process');
(async()=>{const [,,name,ts,outdir='.']=process.argv,FPS=12,b=await chromium.launch(),p=await b.newPage({viewport:{width:1080,height:1920}});
p.on('pageerror',e=>console.log('ERR',e.message));await p.goto('file://'+__dirname+'/film.html');
const D=await p.evaluate(j=>boot(j),JSON.parse(fs.readFileSync(__dirname+'/song.json')));
const shot=async(t,o)=>{await p.evaluate(([n,t])=>render(n,t),[name,t]);return p.screenshot({type:'jpeg',quality:94,...o})};
if(ts&&ts!='all'){for(const t of ts.split(','))await shot(+t,{path:`${outdir}/${name}-${t}.jpg`})}
else{const ff=spawn('ffmpeg',['-y','-loglevel','error','-f','image2pipe','-c:v','mjpeg','-r',FPS,'-i','-','-i',`${__dirname}/${name}.wav`,'-vf','noise=alls=7:allf=t,vignette=PI/7,fps=24,format=yuv420p','-c:v','libx264','-preset','slow','-crf','23','-c:a','aac','-b:a','160k','-shortest','-movflags','+faststart',`${outdir}/${name}.mp4`],{stdio:['pipe','inherit','inherit']});
for(let i=0;i<Math.round(D[name]*FPS);i++){if(!ff.stdin.write(await shot(i/FPS)))await new Promise(r=>ff.stdin.once('drain',r))}ff.stdin.end();await new Promise(r=>ff.on('close',r))}
await b.close()})()
