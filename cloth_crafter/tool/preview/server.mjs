// Serve a complete Flutter build from RAM. Publish by touching build/web/.ready last.
import {createServer} from 'node:http';
import {readFileSync,readdirSync,statSync} from 'node:fs';
import {brotliCompress,constants} from 'node:zlib';
import {promisify} from 'node:util';
import {extname} from 'node:path';
import {mkdir,writeFile,rename} from 'node:fs/promises';
import {Script} from 'node:vm';
import cluster from 'node:cluster';
import {createHash} from 'node:crypto';
import {brotliDecompressSync} from 'node:zlib';
import {BasicTracerProvider,SimpleSpanProcessor} from '@opentelemetry/sdk-trace-base';
import {createClient} from 'redis';

const log=(event,extra={})=>console.log(JSON.stringify({event,ts:new Date().toISOString(),pid:process.pid,...extra}));
const workers=Math.max(1,Math.min(4,Number.parseInt(process.env.CC_WORKERS)||1));
const port=Number(process.env.CC_PORT||5000);
if(cluster.isPrimary&&workers>1){
 cluster.schedulingPolicy=cluster.SCHED_RR;
 for(let i=0;i<workers;i++)cluster.fork();
 let failures=0;
 cluster.on('exit',worker=>{
  if(!worker.exitedAfterDisconnect&&++failures<=3)setTimeout(()=>cluster.fork(),1000);
 });
 setInterval(()=>{failures=0},60000).unref();
}else{
 const samples=[];
 const exporter={
  export(spans,done){
   for(const span of spans){
    const ms=span.duration[0]*1000+span.duration[1]/1e6;
    samples.push(ms);if(samples.length>500)samples.shift();
    log('http',{trace:span.spanContext().traceId,status:span.attributes['http.response.status_code'],ms:+ms.toFixed(2)});
   }
   done({code:0});
  },async shutdown(){}
 };
 const tracer=new BasicTracerProvider({spanProcessors:[new SimpleSpanProcessor(exporter)]}).getTracer('cloth-preview');
 let redis;
 if(process.env.CC_REDIS==='1'){
  redis=createClient({socket:{host:'127.0.0.1',port:6379,connectTimeout:800,reconnectStrategy:false},disableOfflineQueue:true});
  redis.on('error',()=>log('redis_unavailable'));
  try{await redis.connect()}catch{redis=undefined}
 }
 async function encode(raw){
  const key='cc:br:v1:'+createHash('sha256').update(raw).digest('hex');
  const bounded=op=>Promise.race([op,new Promise((_,reject)=>setTimeout(reject,500).unref())]);
  if(redis?.isReady){
   try{
    const data=await bounded(redis.get(key));
    if(data){
     const candidate=Buffer.from(data,'base64');
     if(brotliDecompressSync(candidate,{maxOutputLength:raw.length}).equals(raw))return candidate;
    }
   }catch{log('cache_miss')}
  }
  const br=await compress(raw,{params:{[constants.BROTLI_PARAM_QUALITY]:4}});
  if(redis?.isReady)await bounded(redis.set(key,br.toString('base64'),{EX:86400})).catch(()=>log('cache_skip'));
  return br;
 }
const compress=promisify(brotliCompress);
const root='build/web/';
const mime={'.html':'text/html','.js':'text/javascript','.json':'application/json','.css':'text/css','.wasm':'application/wasm','.png':'image/png','.jpg':'image/jpeg','.webp':'image/webp','.svg':'image/svg+xml','.ttf':'font/ttf','.woff2':'font/woff2','.bin':'application/octet-stream','.otf':'font/otf','.ico':'image/x-icon','.webmanifest':'application/manifest+json'};
let active,stamp,busy=false;
async function publish(){
 if(busy)return;
 busy=true;
 try{
 const version=statSync(root+'.ready',{throwIfNoEntry:false})?.mtimeMs??0;
 if(active&&version===stamp)return;
 const next=new Map();
 for(const file of readdirSync(root,{recursive:true})){
 const type=mime[extname(file)];
 if(!type||!statSync(root+file).isFile())continue;
 const raw=readFileSync(root+file);
 const br=/text|json|wasm|svg/.test(type)&&raw.length>1024?await encode(raw):null;
 next.set('/'+file.replaceAll('\\','/'),{raw,br,type});
 }
 for(const key of ['/index.html','/flutter_bootstrap.js','/main.dart.js']){
 if(!next.get(key)?.raw.length)throw Error('Incomplete build: '+key);
 }
 new Script(next.get('/main.dart.js').raw.toString());
 new Script(next.get('/flutter_bootstrap.js').raw.toString());
 if(!next.get('/index.html').raw.toString().includes('flutter_bootstrap.js'))throw Error('Missing bootstrap');
 active=next;stamp=version;log('published',{files:active.size});
 }catch(e){if(!active)throw e; log('preview_rollback');}
 finally{busy=false;}
}
await publish();
setInterval(publish,5000);
async function snapshot(){
 if(!process.env.CC_BACKUPS||cluster.isWorker&&cluster.worker.id!==1)return;
 const day=new Date().toISOString().slice(0,10);
 const dest=process.env.CC_BACKUPS+'/'+day;
 if(statSync(dest,{throwIfNoEntry:false}))return;
 const temp=dest+'.'+process.pid+'.tmp';
 const files=active;
 for(const [name,file] of files){
  const path=temp+name;
  await mkdir(path.slice(0,path.lastIndexOf('/')),{recursive:true});
  await writeFile(path,file.raw);
 }
 await rename(temp,dest);log('static_backup',{day});
}
const backup=()=>snapshot().catch(()=>log('backup_error'));
backup();setInterval(backup,3600000).unref();
const server=createServer((req,res)=>{
 res.setHeader('X-Content-Type-Options','nosniff');
 res.setHeader('Referrer-Policy','no-referrer');
 if(req.method!=='GET'&&req.method!=='HEAD'){res.writeHead(405);res.end();return;}
 const url=req.url.split('?')[0];
 if(url==='/_metrics'){
  const sorted=[...samples].sort((a,b)=>a-b);
  res.writeHead(200,{'Content-Type':'application/json','Cache-Control':'no-store'});
  res.end(JSON.stringify({worker:process.pid,samples:sorted.length,p95_ms:sorted[Math.ceil(sorted.length*.95)-1]??null}));
  return;
 }
 const span=tracer.startSpan('static.request');
 let finished=false;
 const finish=()=>{if(!finished){finished=true;span.setAttribute('http.response.status_code',res.writableFinished?res.statusCode:499);span.end();}};
 res.once('finish',finish);res.once('close',finish);
 const item=active.get(url==='/'?'/index.html':url);
 if(!item){res.writeHead(404);res.end();return;}
 const use=item.br&&/(?:^|,)\s*br\s*(?:,|$)/i.test(req.headers['accept-encoding']||'');
 res.writeHead(200,{'Content-Type':item.type,'Cache-Control':'no-cache',Vary:'Accept-Encoding',...(use?{'Content-Encoding':'br'}:{})});
 res.end(use?item.br:item.raw);
});
server.headersTimeout=10000;
server.requestTimeout=15000;
server.setTimeout(30000,s=>s.destroy());
server.listen(port,'127.0.0.1',()=>log('ready',{port}));
}