// Browser checks for the Phase 1 booking states, with a fake Supabase.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const page=fs.readFileSync(path.join(__dirname,'..','public','index.html'),'utf8');
const ago=m=>new Date(Date.now()-m*6e4).toISOString();
const stub=`window.supabase={createClient(){const u='u1',T={settings:[{type:'flat',flat:29,pct:5,max:99,diag_fee:199,travel_fee:99,accept_mins:15,noshow_mins:30}],
vendors:[{id:1,owner_id:'x',name:'Fix One',area:'Bopal',eta:45,cats:['laptop'],status:'live',open:true,rating_sum:0,n:0,strikes:0,slot_cap:2},{id:3,owner_id:u,name:'My Shop',area:'Gota',eta:60,cats:['laptop'],status:'live',open:true,rating_sum:0,n:0,strikes:1,slot_cap:2}],
items:[{id:1,vendor_id:1,cat:'laptop',name:'Laptop check-up',price:300,mins:45},{id:2,vendor_id:3,cat:'laptop',name:'Battery',price:900,mins:30}],
vendor_contacts:[],order_otps:[],order_parts:[],leads:[],admins:[{user_id:u}],reviews:[],
orders:[
{id:20,customer_id:u,vendor_id:1,lines:[{name:'Laptop check-up',price:300,q:1}],sub:300,fee:29,pay:'upi',name:'A',phone:'9999999999',addr:'12 Road',slot:'x',st:'unfixable',outcome_fee:199,reason:'Motherboard is dead',created_at:'${ago(300)}'},
{id:21,customer_id:u,vendor_id:1,lines:[{name:'Laptop check-up',price:300,q:1}],sub:300,fee:29,pay:'upi',name:'A',phone:'9999999999',addr:'12 Road',slot:'x',st:'onway',outcome_fee:0,slot_at:'${ago(60)}',created_at:'${ago(90)}'},
{id:22,customer_id:u,vendor_id:1,lines:[{name:'Laptop check-up',price:300,q:1}],sub:300,fee:29,pay:'cash',name:'A',phone:'9999999999',addr:'12 Road',slot:'x',st:'accepted',outcome_fee:0,slot_at:'${new Date(Date.now()+864e5).toISOString()}',created_at:'${ago(5)}'},
{id:30,customer_id:'c2',vendor_id:3,lines:[{name:'Battery',price:900,q:1}],sub:900,fee:29,pay:'upi',name:'B',phone:'9999999998',addr:'5 Lane',slot:'x',st:'accepted',outcome_fee:0,created_at:'${ago(5)}'},
{id:31,customer_id:'c2',vendor_id:3,lines:[{name:'Battery',price:900,q:1}],sub:900,fee:29,pay:'upi',name:'B',phone:'9999999998',addr:'5 Lane',slot:'x',st:'started',outcome_fee:0,created_at:'${ago(5)}'},
{id:32,customer_id:'c2',vendor_id:3,lines:[{name:'Battery',price:900,q:1}],sub:900,fee:29,pay:'upi',name:'B',phone:'9999999998',addr:'5 Lane',slot:'x',st:'waiting',outcome_fee:0,reason:'Battery arrives Monday',created_at:'${ago(5)}'}]};
window.__calls=[];const q=d=>{const p=Promise.resolve({data:d,error:null});for(const m of['select','order','eq','limit','delete','insert','update'])p[m]=()=>p;return p};
return{from:n=>q(T[n]),rpc:(n,a)=>{__calls.push([n,a]);return q(n==='place_order'?40:n==='booking_contacts'?[]:n==='sales_report'?[]:n==='slot_load'?[{slot:'Instant',n:2}]:'ok')},auth:{onAuthStateChange:f=>setTimeout(()=>f('S',{user:{id:u}}),0),signOut(){}}}}}`;
(async()=>{const b=await chromium.launch(),errs=[];let bad=0;const ok=(n,v)=>{if(!v)bad++;console.log(v?'ok  ':'FAIL',n)};
const mk=async(lang)=>{const p=await b.newPage({viewport:{width:1100,height:900}});p.on('pageerror',e=>errs.push(e.message));
 if(lang)await p.addInitScript(l=>localStorage.setItem('quickseva-lang',l),lang);
 await p.route('**/*',r=>{const x=r.request().url();if(x==='http://qs.test/')return r.fulfill({contentType:'text/html',body:page});if(x.includes('supabase'))return r.fulfill({contentType:'text/javascript',body:stub});return r.abort()});
 await p.goto('http://qs.test/#bookings');await p.waitForTimeout(300);return p};
const calls=p=>p.evaluate(()=>__calls);
let p=await mk();const t=await p.innerText('main');
ok('not fixable shows label, note and fee',t.includes('Not fixable')&&t.includes('Motherboard is dead')&&t.includes('Diagnosis fee')&&t.includes('₹199'));
ok('not fixable can be reviewed',await p.locator('[data-a=review][data-v=QS20]').count()===1);
ok('late visit shows no-show button',await p.locator('[data-s=noshow_shop][data-v=QS21]').count()===1);
ok('future visit hides no-show button',await p.locator('[data-s=noshow_shop][data-v=QS22]').count()===0);
await p.click('[data-s=cancelled][data-v=QS21]');ok('cancel on the way warns about travel fee',(await p.innerText('#dlg')).includes('travel fee of ₹99'));await p.click('#dlg >> text=Go back');
await p.click('[data-s=noshow_shop][data-v=QS21]');await p.click('[data-ok]');await p.waitForTimeout(100);
ok('no-show sent',(await calls(p)).some(c=>c[0]==='order_action'&&c[1].p_order===21&&c[1].p_to==='noshow_shop'));
await p.goto('http://qs.test/#vendor');await p.waitForTimeout(200);
ok('shop sees strikes',(await p.innerText('main')).includes('Strikes: 1'));
ok('paused job shows note and resume',(await p.innerText('main')).includes('Battery arrives Monday')&&await p.locator('[data-s=started][data-v=QS32]').count()===1);
await p.click('[data-a=why][data-v=QS30]');await p.fill('#wy','Technician is unwell');await p.click('#dlg button.b.d');await p.waitForTimeout(100);
ok("can't come sends reason",(await calls(p)).some(c=>c[0]==='order_action'&&c[1].p_order===30&&c[1].p_to==='shop_cancelled'&&c[1].p_reason==='Technician is unwell'));
await p.click('[data-a=why][data-v=QS31][data-s=unfixable]');ok('not fixable form shows the fee',(await p.innerText('#dlg')).includes('Diagnosis fee: ₹199'));await p.click('#dlg [data-a=close]');
await p.fill('#vcap','3');await p.press('#vcap','Tab');await p.waitForTimeout(100);
await p.goto('http://qs.test/#shop-1');await p.waitForTimeout(200);await p.click('main [data-a=inc]');await p.click('main [data-a=checkout]');await p.waitForTimeout(200);
const o0=await p.$eval('#bs option',o=>[o.disabled,o.textContent,o.value]);ok('full instant slot is disabled',o0[0]&&o0[1].includes('Full'));
ok('fees shown before booking',(await p.innerText('#dlg')).includes('Diagnosis fee if it cannot be fixed: ₹199'));
await p.fill('#bn','Asha');await p.fill('#bp','9888888888');await p.fill('#ba','12 Test Road');await p.click('text=Confirm booking');await p.waitForTimeout(200);
const po=(await calls(p)).find(c=>c[0]==='place_order')?.[1];ok('booking sends slot start time',!!po&&!po.p_slot.startsWith('Instant')&&/T/.test(po.p_slot_at||''));
await p.click('#dlg [data-a=close]');await p.goto('http://qs.test/#admin');await p.waitForTimeout(200);await p.fill('#rd','149');await p.click('text=Save rules');await p.waitForTimeout(100);
const ar=(await calls(p)).find(c=>c[0]==='admin_rules')?.[1];ok('admin saves visit rules',ar?.p_diag===149&&ar?.p_travel===99&&ar?.p_accept===15&&ar?.p_noshow===30);
p=await mk('gu');const g=await p.innerText('main');ok('Gujarati labels for new states',g.includes('રિપેર શક્ય નથી')&&g.includes('દુકાનની નોંધ:')&&!g.includes('Not fixable'));
p=await mk('hi');const h=await p.innerText('main');ok('Hindi labels for new states',h.includes('रिपेयर संभव नहीं')&&h.includes('जांच शुल्क'));
console.log('page errors',errs);await b.close();process.exit(bad||errs.length?1:0)})();
