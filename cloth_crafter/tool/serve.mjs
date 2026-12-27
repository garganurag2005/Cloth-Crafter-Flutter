// Serve a complete Flutter build from RAM. Publish by touching build/web/.ready last.
import {createServer} from 'node:http';
import {readFileSync,readdirSync,statSync} from 'node:fs';
import {brotliCompress,constants} from 'node:zlib';
import {promisify} from 'node:util';
import {extname} from 'node:path';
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
 const br=/text|json|wasm|svg/.test(type)&&raw.length>1024?await compress(raw,{params:{[constants.BROTLI_PARAM_QUALITY]:4}}):null;
 next.set('/'+file.replaceAll('\\','/'),{raw,br,type});
 }
 for(const key of ['/index.html','/flutter_bootstrap.js','/main.dart.js']){
 if(!next.get(key)?.raw.length)throw Error('Incomplete build: '+key);
 }
 active=next;stamp=version;console.log('Ready on http://127.0.0.1:5000');
 }catch(e){if(!active)throw e; console.error('Keeping previous build',e.message);}
 finally{busy=false;}
}
await publish();
setInterval(publish,15000);
createServer((req,res)=>{
 const url=req.url.split('?')[0];
 const item=active.get(url==='/'?'/index.html':url);
 if(!item){res.writeHead(404);res.end();return;}
 const use=item.br&&/(?:^|,)\s*br\s*(?:,|$)/i.test(req.headers['accept-encoding']||'');
 res.writeHead(200,{'Content-Type':item.type,'Cache-Control':'no-cache',Vary:'Accept-Encoding',...(use?{'Content-Encoding':'br'}:{})});
 res.end(use?item.br:item.raw);
}).listen(5000,'127.0.0.1');
