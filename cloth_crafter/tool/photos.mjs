import {readFile} from 'node:fs/promises';
import {initializeApp,deleteApp} from 'firebase/app';
import {getAuth,connectAuthEmulator,signInWithEmailAndPassword} from 'firebase/auth';
import {getFirestore,connectFirestoreEmulator,doc,getDoc,updateDoc,arrayUnion} from 'firebase/firestore';
import {getStorage,connectStorageEmulator,ref,uploadBytes,getBytes,getMetadata} from 'firebase/storage';
const app=initializeApp({projectId:'demo-cloth',apiKey:'fake-key',storageBucket:'demo-cloth.appspot.com'});
const auth=getAuth(app),db=getFirestore(app),storage=getStorage(app);
connectAuthEmulator(auth,'http://127.0.0.1:9099',{disableWarnings:true});
connectFirestoreEmulator(db,'127.0.0.1',8080);
connectStorageEmulator(storage,'127.0.0.1',9199);
for(const [role,names] of [['tailor',['anarkali','indigo']],['boutique',['lehenga','satin']]]){
 const {user}=await signInWithEmailAndPassword(auth,role+'@example.com','CraftDemo42!');
 const profile=doc(db,'providers',user.uid);
 const existing=(await getDoc(profile)).data().photos;
 const files=names.map(n=>n+'.png').filter(n=>!existing.includes(n)).slice(0,8-existing.length);
 for(const file of files){
  const image=ref(storage,'portfolio/'+user.uid+'/'+file);
  const bytes=await readFile(new URL('./dresses/'+file,import.meta.url));
  try{await getMetadata(image)}catch(e){
    if(e.code!=='storage/object-not-found')throw e;
    await uploadBytes(image,bytes,{contentType:'image/png'});
  }
  if(!Buffer.from(await getBytes(image)).equals(bytes))throw Error(file);
 }
 if(files.length)await updateDoc(profile,{photos:arrayUnion(...files)});
 console.log(role,(await getDoc(profile)).data().photos);
}
await deleteApp(app);
