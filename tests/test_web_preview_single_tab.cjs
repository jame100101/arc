// Browser acceptance for a separately staged local ARC Web build.
// Usage: node tests/test_web_preview_single_tab.cjs <Chromium> <localhost URL> [baseline]
const {chromium}=require(process.env.ARC_PLAYWRIGHT_MODULE || 'playwright');
const assert=require('node:assert/strict');
const site=new URL(process.argv[3]);
assert(site.protocol==='http:' && ['127.0.0.1','localhost'].includes(site.hostname),'use a disposable loopback stage');
const url=site.href;
const mode=process.argv[4]||'fixed';
assert(['fixed','baseline'].includes(mode));
const key='arc.camera-distance.v1:'+new URL('.',url).pathname;
async function read(page) {
 return page.evaluate(()=>new Promise((ok,no)=>{
  const req=indexedDB.open('/userfs');
  req.onupgradeneeded=()=>req.transaction.abort();
  req.onerror=()=>ok({});
  req.onsuccess=()=>{
   const db=req.result, tx=db.transaction('FILE_DATA','readonly'), s=tx.objectStore('FILE_DATA'), out={};
   const cursor=s.openCursor();
   cursor.onsuccess=()=>{const cur=cursor.result;if(!cur)return;const k=String(cur.key);
    if(/\/arc_web_preview_v1\.json(?:\.bak)?$/.test(k))out[k]=new TextDecoder().decode(cur.value.contents);
    cur.continue();
   };
   tx.oncomplete=()=>{db.close();ok(out)};
   tx.onabort=()=>{db.close();no(tx.error)};
  };
 }));
}
function unpack(r){const d={};for(const [k,v] of Object.entries(r))d[k.endsWith('.bak')?'backup':'main']=JSON.parse(v);return d;}
async function until(page,condition){
 for(let i=0;i<60;i++){const x=unpack(await read(page));if(condition(x))return x;await page.waitForTimeout(250);}
 throw Error('Expected persisted profile not found: '+JSON.stringify(unpack(await read(page))));
}
(async()=>{
 const b=await chromium.launch({executablePath:process.argv[2],args:['--no-sandbox','--disable-dev-shm-usage','--enable-unsafe-swiftshader']});
 try{
  const ctx=await b.newContext({viewport:{width:960,height:600}});
  const errors=[];
  const multiTabMessage='ARC 已在另一个标签页运行。关闭它后，再刷新此页。';
  const pointerActivationMessage='NotAllowedError: A user gesture is required to request Pointer Lock.';
  const unexpectedErrors=()=>errors.filter(message=>message!==multiTabMessage && message!==pointerActivationMessage);
  async function page(){
   const p=await ctx.newPage();p.on('pageerror',e=>errors.push(String(e)));p.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
   await p.goto(url,{waitUntil:'domcontentloaded'});return p;
  }
  const menu=p=>p.waitForFunction(()=>!document.querySelector('#status'),{},{timeout:70000});
  const lock=(p,want)=>p.waitForFunction(x=>!!document.pointerLockElement===x,want,{timeout:40000});
  const a=await page();await menu(a);
  await a.mouse.click(127,358);
  const prior=await until(a,r=>r.main?.character_id!=='human' && r.main?.generation===1);
  console.log('Initial durable profile',JSON.stringify(prior));
  const z=await page();
  if(mode==='fixed'){
   await z.getByText('ARC 已在另一个标签页运行。').waitFor({timeout:40000});
   assert.deepEqual(unpack(await read(z)),prior);
   assert.equal(await z.evaluate(()=>performance.getEntriesByType('resource').some(r=>/\/(index\.wasm|index\.pck)$/.test(new URL(r.name).pathname))),false);
   await a.bringToFront();await a.mouse.click(268,358);
   const latest=await until(a,r=>r.main?.character_id==='human'&&r.main?.generation===2);
   const durableBytes=await read(a);
   await a.close();
   await z.reload({waitUntil:'domcontentloaded'});await menu(z);
   assert.deepEqual(await read(z),durableBytes);
   await z.keyboard.press('Enter');await z.waitForTimeout(7000);
   if(!await z.evaluate(()=>document.pointerLockElement))await z.mouse.click(480,300);
   await lock(z,true);await z.keyboard.press('Escape');await lock(z,false);
   await z.mouse.click(823,254.25);
   await z.waitForFunction(k=>Number(localStorage.getItem(k))===4.2,key,{timeout:35000});
   await z.waitForTimeout(6500);
   assert.deepEqual(await read(z),durableBytes);
   assert.deepEqual(unexpectedErrors(),[]);
   console.log(JSON.stringify({fixed:true,generation:latest.main.generation,afterOrdinaryZoom:'same main and backup',errors}));
   return;
  }
  await menu(z);await z.keyboard.press('Enter');await z.waitForTimeout(7000);
  if(!await z.evaluate(()=>document.pointerLockElement))await z.mouse.click(480,300);
  await lock(z,true);await z.keyboard.press('Escape');await lock(z,false);
  await a.bringToFront();await a.mouse.click(268,358);
  const latest=await until(a,r=>r.main?.character_id==='human'&&r.main?.generation===2);
  console.log('A changed character',JSON.stringify(latest));
  await z.bringToFront();await z.mouse.click(823,254.25);
  await z.waitForFunction(k=>Number(localStorage.getItem(k))===4.2,key,{timeout:35000});
  const after=await until(z,r=>r.main?.generation===1);
  console.log('B changed only zoom',JSON.stringify(after));
  await a.close();await z.close();
  const c=await page();await menu(c);
  assert.deepEqual(unpack(await read(c)),after);
  assert.deepEqual(unexpectedErrors(),[]);
  console.log(JSON.stringify({reproduced:true,before:latest.main.generation,after:after.main.generation,character:after.main.character_id,thirdTab:true,errors}));
 }finally{await b.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
