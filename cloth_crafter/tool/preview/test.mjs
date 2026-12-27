import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {mkdtempSync,mkdirSync,writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {setTimeout as wait} from 'node:timers/promises';
const cwd=mkdtempSync(join(tmpdir(),'cc-smoke-'));
const dir=join(cwd,'build/web');
mkdirSync(dir,{recursive:true});
function put(name,text){writeFileSync(join(dir,name),text);}
put('index.html','<script src="flutter_bootstrap.js"></script>');
put('flutter_bootstrap.js','void 0;');
const js='void 1;'.repeat(500);
put('main.dart.js',js);
const child=spawn(process.execPath,[fileURLToPath(new URL('./server.mjs',import.meta.url))],{cwd,env:{...process.env,CC_WORKERS:'1',CC_PORT:'15163',CC_REDIS:'0',CC_BACKUPS:''},windowsHide:true});
let log='';
child.stdout.on('data',chunk=>log+=chunk);
child.stderr.on('data',chunk=>console.error(String(chunk)));
async function until(event){
 for(let i=0;i<150&&!log.includes(event);i++)await wait(100);
 assert.ok(log.includes(event),event);
}
const read=(path,opts)=>fetch('http://127.0.0.1:15163/'+path,opts);
try{
 await until('"ready"');
 const result=await read('main.dart.js',{headers:{'Accept-Encoding':'br'}});
 assert.equal(result.headers.get('content-encoding'),'br');
 assert.equal(await result.text(),js);
 assert.equal((await read('live.json')).status,404);
 assert.equal((await read('',{method:'POST'})).status,405);
 put('main.dart.js','const broken = ;');
 put('.ready','');
 await until('preview_rollback');
 assert.equal(await (await read('main.dart.js')).text(),js);
 const m=await (await read('_metrics')).json();
 assert.ok(m.samples>=3&&m.p95_ms>=0);
 console.log('PASS Brotli, rollback, method restrictions, static allowlist and p95',m);
}finally{child.kill();}
