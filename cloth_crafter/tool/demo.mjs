import {initializeApp} from 'firebase/app';
import {getAuth,connectAuthEmulator,createUserWithEmailAndPassword,signInWithEmailAndPassword} from 'firebase/auth';
import {Bytes,deleteDoc,getFirestore,connectFirestoreEmulator,doc,getDoc,setDoc,updateDoc,serverTimestamp,Timestamp,collection,query,where,getDocs} from 'firebase/firestore';
import {getStorage,connectStorageEmulator,ref,uploadBytes,getBytes} from 'firebase/storage';
import assert from 'node:assert/strict';

const projectId='demo-cloth', stamp=serverTimestamp, id=()=>doc(collection(customer.db,'orders')).id;
async function user(role){
 const app=initializeApp({projectId,apiKey:'fake-key',storageBucket:projectId+'.appspot.com'},role);
 const auth=getAuth(app),db=getFirestore(app),storage=getStorage(app);
 connectAuthEmulator(auth,'http://127.0.0.1:9099',{disableWarnings:true});
 connectFirestoreEmulator(db,'127.0.0.1',8080);
 connectStorageEmulator(storage,'127.0.0.1',9199);
 const args=[auth,role.toLowerCase()+'@example.com','CraftDemo42!'];
 const {user:{uid}}=await createUserWithEmailAndPassword(...args).catch(e=>{
 if(e.code==='auth/email-already-in-use')return signInWithEmailAndPassword(...args);
 throw e;
 });
 const d=p=>doc(db,p),write=(p,v)=>setDoc(d(p),v),read=p=>getDoc(d(p)),edit=(p,v)=>updateDoc(d(p),v);
 if(!(await read('accounts/'+uid)).exists())await write('accounts/'+uid,{role});
 const info={role,city:'Jaipur',name:{Customer:'Asha',Tailor:'Ravi',Boutique:'Iris Studio'}[role]};
 if(role==='Customer')await write('customers/'+uid,info);
 else await write('providers/'+uid,{...info,skills:'Embroidery',services:'Stitching, alterations',prices:'₹500–2000',experience:'5 years',available:true,photos:(await read('providers/'+uid)).data()?.photos??[]});
 return {uid,db,read,write,edit,file:p=>ref(storage,p)};
}
const denied=p=>assert.rejects(p,e=>['permission-denied','storage/unauthorized'].includes(e.code));
const start=status=>({status,history:{[status]:stamp()}});
const step=(u,p,status,v={})=>u.edit(p,{status,['history.'+status]:stamp(),...v});
const chat=(u,p)=>u.write(p+'/messages/'+id(),{author:u.uid,time:stamp(),text:'Can we meet tomorrow?'});
const customer=await user('Customer'),t=await user('Tailor'),b=await user('Boutique');
const c=customer,order=id(),o='orders/'+order,photo='references/'+c.uid+'/'+order+'/sample';
const date=Timestamp.fromMillis(Date.now()+86400000*7);
const bytes=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=','base64');
await uploadBytes(c.file(photo),bytes,{contentType:'image/png'});
const portfolio='portfolio/'+t.uid+'/'+id();
await uploadBytes(t.file(portfolio),bytes,{contentType:'image/png'});
await getBytes(c.file(portfolio));
await denied(uploadBytes(c.file('portfolio/'+c.uid+'/'+id()),bytes,{contentType:'image/png'}));
await denied(uploadBytes(b.file('portfolio/'+t.uid+'/'+id()),bytes,{contentType:'image/png'}));
await denied(uploadBytes(c.file(photo+'2'),bytes,{contentType:'text/plain'}));
const req={owner:c.uid,peer:t.uid,name:'Asha',provider:'Ravi',title:'Kurta',measurements:'Chest 36 in',notes:'Blue',preferred:date,service:'Stitching',photos:['sample'],...start('Requested')};
await c.write(o,req);
await denied(uploadBytes(c.file(photo+'3'),bytes,{contentType:'image/png'}));
await denied(c.edit(o,{peer:b.uid}));
await denied(t.edit(o,{measurements:'new'}));
await denied(t.edit(o,{...start('Quoted'),amount:500,delivery:date}));
await getBytes(t.file(photo));
await denied(getBytes(b.file(photo)));
await denied(b.read(o));
await denied(t.read('customers/'+c.uid));
await denied(c.edit('accounts/'+c.uid,{role:'Boutique'}));
await denied(step(c,o,'Confirmed'));
await denied(step(t,o,'Delivered'));
await step(t,o,'Quoted',{amount:900,delivery:date});
await denied(step(c,o,'Confirmed',{amount:1}));
await step(c,o,'Confirmed');
await denied(step(c,o,'Quote declined'));
await denied(step(t,o,'In progress',{amount:1000}));
await chat(t,o); await chat(c,o); await denied(chat(b,o));
await denied(getDocs(collection(b.db,o+'/messages')));
assert.equal((await getDocs(collection(c.db,o+'/messages'))).size,2);
if(!process.env.CHAT_LIMIT){
const call=o+'/calls/current', voice=o+'/messages/'+id();
await c.write(voice,{author:c.uid,time:stamp(),voice:Bytes.fromUint8Array(new Uint8Array(200)),text:'Voice message'});
assert.equal((await t.read(voice)).data().voice.toUint8Array().length,200);
await denied(b.read(voice));
await denied(c.write(o+'/messages/'+id(),{author:c.uid,time:stamp(),voice:Bytes.fromUint8Array(new Uint8Array(640045)),text:'Voice message'}));
await c.write(call,{caller:c.uid,session:id(),offer:'offer',started:stamp()});
await denied(b.read(call));await denied(c.edit(call,{answer:'self'}));
await denied(t.edit(call,{offer:'replacement'}));
await t.edit(call,{answer:'answer'});
await denied(t.edit(call,{answer:'again'}));
await denied(deleteDoc(doc(b.db,call)));
await deleteDoc(doc(t.db,call));
console.log('PASS private audio, size cap and call lifecycle');
}
const review={peer:t.uid,stars:5,text:'Perfect fit'};
await denied(c.write('reviews/'+order,review));
for(const state of ['In progress','Ready','Delivered'])await step(t,o,state);
const result=(await c.read(o)).data();
assert.equal(result.amount,900); assert.equal(Object.keys(result.history).length,6);
await c.write('reviews/'+order,review);
await denied(c.write('reviews/'+order,review));
for(const quoted of [true,false]){
 const path='orders/'+id();
 await c.write(path,{...req,peer:b.uid,provider:'Iris Studio',photos:[]});
 if(quoted){await step(b,path,'Quoted',{amount:750,delivery:date});await step(c,path,'Quote declined');}
 else await step(b,path,'Declined');
}
console.log('PASS orders, privacy, photos, chat, declines and review');
for(const hire of [true,false]){
 const job=id(),title='Embroidery specialist';
 await b.write('jobs/'+job,{peer:b.uid,title,skills:'Embroidery',city:'Jaipur',pay:'₹25000/month',type:'Full time'});
 const a='applications/'+job+'_'+t.uid,application={owner:t.uid,peer:b.uid,job,title,...start('Applied')};
 await t.write(a,application);
 await denied(t.write(a+'copy',application));
 await denied(t.write(a,application)); await denied(c.read(a)); await denied(step(t,a,'Hired'));
 await chat(t,a);await chat(b,a);await denied(chat(c,a));
 await step(b,a,'Shortlisted');
 const final=hire?'Hired':'Rejected';
 await step(b,a,final);
 assert.equal((await t.read(a)).data().status,final);
 assert.equal((await getDocs(query(collection(b.db,'applications'),where('peer','==',b.uid),where('job','==',job)))).size,1);
}
await import('./photos.mjs');
console.log('PASS hiring, duplicate prevention, chat and rejection');
process.exit(0);
