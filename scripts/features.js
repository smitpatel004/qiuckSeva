// Friendlier booking, symptom helper, saved shops, confirmations, shop checklist. Runs after patch.js.
const fs=require('fs'),path=require('path');
const file=[path.join('public','index.html'),path.join(__dirname,'public','index.html')].find(f=>fs.existsSync(f));
if(!file)throw Error('public/index.html not found');
let s=fs.readFileSync(file,'utf8');
const r=(a,b,want=1)=>{const n=s.split(a).length-1;if(n!==want)throw Error('match '+n+': '+a.slice(0,90));s=s.split(a).join(b)};

/* page shell */
r('<link rel="icon"','<meta name="theme-color" content="#0b1638"><meta property="og:title" content="QuickSeva: computer repair at home"><meta property="og:description" content="See every price before you book. Pay after the fix."><meta property="og:type" content="website"><link rel="icon"');
r('#demo{background',`.shop{transition:transform .15s}a.shop:hover{transform:translateY(-3px)}.tip{background:var(--ps);border:0;margin-top:14px}.note{background:var(--soft);border-radius:12px;padding:10px 14px;margin-top:12px}
.how{grid-template-columns:repeat(auto-fit,minmax(min(100%,240px),1fr))}.num{display:grid;place-items:center;width:36px;height:36px;border-radius:50%;background:var(--ps);color:var(--link);font-weight:800;margin-bottom:10px}
details{border-bottom:1px solid var(--line);padding:4px 0}summary{cursor:pointer;font-weight:700;padding:11px 0}details p{padding-bottom:12px}.todo{display:flex;gap:10px;align-items:center;padding:5px 0}
#demo{background`);
r('(+v.id.slice(1)||0)%6','(+v.id||0)%6',2);

/* saved shops, stored on this device */
r("let F={cat:''","let fav=[],sym=-1;try{const f=JSON.parse(localStorage.getItem('quickseva-saved'));if(Array.isArray(f))fav=f}catch{}\nlet F={cat:''");
r("a.sort((x,y)=>(y.open-x.open)||","a.sort((x,y)=>(y.open-x.open)||(fav.includes(y.id)-fav.includes(x.id))||");
r('<div class="in"><h3>${E(v.name)}</h3>','<div class="in"><div class="r sb"><h3>${E(v.name)}</h3>${fav.includes(v.id)?\'<span class="t">Saved</span>\':\'\'}</div>');
r("${v.open?'Arrives in about '+v.eta+' min':'Closed now'}</span></div></div>","${v.open?'Arrives in about '+v.eta+' min':'Closed now'}</span><button class=\"b\" data-a=\"fav\" data-v=\"${v.id}\" aria-pressed=\"${fav.includes(v.id)}\">${fav.includes(v.id)?'♥ Saved':'♡ Save shop'}</button><button class=\"b\" data-a=\"share\" data-v=\"${v.id}\">Share</button></div></div>");

/* home: symptom helper, how it works, questions, kinder empty states */
r("/* customer */",`/* symptom helper */
const SY=[["It won't turn on",'laptop','Plug in the charger and wait 10 minutes. Then hold the power button for 30 seconds, let go and press it once.'],['It is very slow','upgrade','Restart it, close programs you are not using, and check that the drive still has free space.'],['Screen is cracked or flickering','screen','If it only flickers, restart it once. If it is cracked, do not press on it, and copy your files while you still can.'],['Pop-ups or virus warnings','software','Disconnect from the internet. Never call a phone number shown in a pop-up, and do not pay anyone through it.'],['My files are missing','data','Look in the Recycle Bin. If they are not there, stop using the device, because saving new files can overwrite the lost ones.'],["Printer won't print",'printer','Turn the printer and computer off and on, check the paper, and clear any stuck jobs.'],['Wi-Fi keeps dropping','network','Unplug the router for 30 seconds, plug it back in and wait two minutes.']];
const helper=()=>\`<div class="card" style="margin-top:12px"><h3>Not sure what is wrong? Pick what you see.</h3><div class="r" style="margin-top:12px">\${SY.map((x,i)=>\`<button class="b \${sym===i?'p':''}" aria-pressed="\${sym===i}" data-a="sym" data-v="\${i}">\${x[0]}</button>\`).join('')}</div>\${SY[sym]?\`<div class="card tip" role="status"><b>Try this first, it is free</b><p>\${SY[sym][2]}</p><p class="m" style="margin-top:6px">Still stuck? Choose a shop for \${C[SY[sym][1]].toLowerCase()} below.</p></div>\`:''}</div>\`;
const feeText=()=>!ready?'You see the exact fee in your cart before you book.':S.fee.type==='flat'?'It is '+R(S.fee.flat)+' for each booking.':'It is '+S.fee.pct+'% of the services, and never more than '+R(S.fee.max)+'.';
const how=()=>\`<section class="w"><h2 style="margin-bottom:14px">How your visit works</h2><div class="g how">\${[['Choose a price','Compare shops and see your full bill before you book.'],['Share your OTP','Give the 4-digit code only when the technician is at your door.'],['Pay after the fix','Pay the shop by UPI or cash once the repair is done.']].map((x,i)=>\`<div class="card"><span class="num">\${i+1}</span><h3>\${x[0]}</h3><p class="m">\${x[1]}</p></div>\`).join('')}</div>
<h2 style="margin:34px 0 8px">Good to know</h2>\${[['What if my device needs a spare part?','The shop sends you the part and its price in My bookings. It is added to your bill only if you approve it.'],['Can I cancel?','Yes. You can cancel free until the technician starts travelling.'],['What is the convenience fee?',feeText()+' It is shown before you confirm.'],['How do I keep my files safe?','Copy important files to another drive before the visit if you can, and sign out of banking and email.']].map(x=>\`<details><summary>\${x[0]}</summary><p>\${x[1]}</p></details>\`).join('')}</section>\`;

/* customer */`);
r("${ic(k)}${n}</button>`).join('')}</div>\n","${ic(k)}${n}</button>`).join('')}</div>${helper()}\n");
r('<section style="background:var(--soft)"><div class="w r sb"><div><h2>Run a repair shop?','${how()}<section style="background:var(--soft)"><div class="w r sb"><div><h2>Run a repair shop?');
r("||`<p>${!ready?'Loading shops...':S.vendors.some(v=>v.status==='live')?'No shop matches. Clear the search or choose another category.':'No shops are live yet. Run a repair shop? Add yours below.'}</p>`","||(!ready?'<p>Loading shops...</p>':S.vendors.some(v=>v.status==='live')?'<div class=\"card g\"><p>No shop matches this search.</p><div><button class=\"b o\" data-a=\"clear\">Show all shops</button></div></div>':'<div class=\"card g\"><h3>We are just getting started in Ahmedabad</h3><p class=\"m\">No shops are taking bookings yet. Please check back soon. If you run a repair shop, you can be the first.</p><div><button class=\"b p\" data-a=\"join\">Add your shop</button></div></div>')");

/* bookings */
r("const order=o=>{",`const NOTE={placed:'The shop has your request. You can cancel free until the technician starts travelling.',accepted:'Good news, the shop has accepted. Copy your important files now if you can.',onway:'Your technician is on the way. Keep the device and its charger ready.',started:'Your repair is under way. Nothing is added to the bill unless you approve it.',done:'All done. Thank you for booking with QuickSeva.',rejected:'Sorry, this shop could not take the job. You have nothing to pay, and another shop may be free.',cancelled:'This booking is cancelled. You have nothing to pay.'};
const order=o=>{`);
r("${['accepted','onway'].includes(o.st)?`<div class=\"r\" style","<p class=\"note\">${NOTE[o.st]}</p>\n${['accepted','onway'].includes(o.st)?`<div class=\"r\" style");
r("`<span class=\"m\">You rated ${o.rated} ★</span>`:''}</div></div>`};","`<span class=\"m\">You rated ${o.rated} ★</span>`:''}${o.st==='done'?`<button class=\"b o\" data-a=\"again\" data-v=\"${o.id}\">Book again</button>`:['rejected','cancelled'].includes(o.st)?'<a class=\"b o\" href=\"#home\">Find another shop</a>':''}</div></div>`};");

/* checkout: same-day times, details filled from the last booking */
r("[1,2,3].map(n=>new Date","[0,1,2,3].map(n=>new Date");
r("days().flatMap(d=>['9 AM to 12 PM','12 to 4 PM','4 to 8 PM'].map(","days().flatMap((d,i)=>['9 AM to 12 PM','12 to 4 PM','4 to 8 PM'].filter((t,j)=>i||new Date().getHours()<[9,12,16][j]).map(");
r("if(!v||!s)return;open(","if(!v||!s)return;const p=S.orders.find(o=>o.mine)||{};open(");
r('<input id="bn" name="name" required','<input id="bn" name="name" value="${E(p.name)}" required');
r('<input id="bp" name="phone" required','<input id="bp" name="phone" value="${E(p.phone)}" required');
r('autocomplete="street-address"></textarea>','minlength="5" maxlength="400" autocomplete="street-address">${E(p.addr)}</textarea>');
r("go('bookings');toast('Booked. The shop will confirm soon.')","go('bookings');open(`<div class=\"g\"><h2>You are booked</h2><p>Your booking number is <b>QS${x.d}</b>. Here is what happens next:</p><div><div class=\"todo\"><span class=\"num\" style=\"margin:0\">1</span>The shop accepts your booking.</div><div class=\"todo\"><span class=\"num\" style=\"margin:0\">2</span>Your OTP and the shop phone number appear here.</div><div class=\"todo\"><span class=\"num\" style=\"margin:0\">3</span>You pay only after the fix.</div></div><button class=\"b p\" data-a=\"close\">See my booking</button></div>`)");

/* login */
r('autocomplete="current-password"></label>','autocomplete="current-password"></label><label class="c"><input type="checkbox" id="showpw">Show password</label>');
r("if(error)return toast(error.message);if(!data.session)","if(error)return toast(/invalid login/i.test(error.message)?'Email or password is not right. New here? Choose Create account.':/not confirmed/i.test(error.message)?'Please open the link in your email first, then log in.':error.message);if(!data.session)");
r("if(t.id==='area')","if(t.id==='showpw')$('#lp').type=t.checked?'text':'password';else if(t.id==='area')");
r("const join=()=>{if(!U){after=join;return login()}","const join=()=>{if(!U){after=join;return login()}if(V(S.me)){location.hash='vendor';return}");

/* shop owner checklist and service name ideas */
r("const vendor=()=>{",`const todo=v=>{const a=[['Add your shop details',true],['Add your services and prices',v.items.length>0],['Get approved by QuickSeva',v.status==='live']],n=a.filter(x=>x[1]).length;return n===3||v.status==='blocked'?'':\`<div class="card"><h3>\${n} of 3 steps done. Finish these to get customers.</h3>\${a.map(x=>\`<div class="todo"><span class="t \${x[1]?'ok':'warn'}">\${x[1]?'Done':'To do'}</span>\${x[0]}</div>\`).join('')}\${v.items.length?'':'<div style="margin-top:10px"><button class="b p" data-a="tab" data-v="menu">Add services</button></div>'}</div>\`};
const IDEAS=['Laptop check-up','Keyboard replacement','Battery replacement','Laptop screen replacement','Windows installation','Virus removal','Data recovery check-up','SSD installation','RAM upgrade','Printer setup','Wi-Fi router setup','CCTV camera installation'];
const vendor=()=>{`);
r('<div class="g stat">${stat(\'Your earnings\'','${todo(v)}${v.status===\'live\'?`<div><button class="b o" data-a="share" data-v="${v.id}">Share your shop link</button></div>`:\'\'}<div class="g stat">${stat(\'Your earnings\'');
r('<input id="in" name="name" required maxlength="80"></label>','<input id="in" name="name" required minlength="2" maxlength="80" list="ideas" placeholder="For example, Virus removal"><datalist id="ideas">${IDEAS.map(x=>`<option value="${x}">`).join(\'\')}</datalist></label>');

/* actions, and a question before anything that cannot be undone */
r("const A={cat:d=>{F.cat=F.cat===d.v?'':d.v;draw()},",`const ASK=d=>d.a==='st'&&d.s==='cancelled'?['Cancel this booking?','The shop will see that you cancelled. You have nothing to pay.','Yes, cancel it']:d.a==='st'&&d.s==='rejected'?['Decline this booking?','The customer will need to choose another shop.','Yes, decline it']:d.a==='del'?['Remove this service?','Customers will no longer be able to book it.','Yes, remove it']:d.a==='settle'?['Mark fees as settled?','Do this only after '+E(V(d.v)?.name)+' has paid you '+R(bal(d.v))+'.','Yes, I have been paid']:d.a==='vs'&&d.s==='blocked'?['Block '+E(V(d.v)?.name)+'?','Customers will not see this shop until you make it live again.','Yes, block it']:null;
const A={cat:d=>{sym=-1;F.cat=F.cat===d.v?'':d.v;draw()},
 sym:d=>{sym=sym===+d.v?-1:+d.v;F.cat=SY[sym]?SY[sym][1]:'';draw();$('[data-a=sym][data-v="'+d.v+'"]')?.focus({preventScroll:true})},
 clear:()=>{sym=-1;F.cat=F.q='';F.open=false;draw()},
 fav:d=>{const on=fav.includes(d.v);fav=on?fav.filter(x=>x!==d.v):[...fav,d.v];try{localStorage.setItem('quickseva-saved',JSON.stringify(fav))}catch{}draw();toast(on?'Removed from saved shops':'Saved. This shop now shows first among open shops.')},
 share:async d=>{const url=location.origin+'/#shop-'+d.v;try{if(navigator.share)await navigator.share({title:V(d.v)?.name+' on QuickSeva',url});else{await navigator.clipboard.writeText(url);toast('Shop link copied')}}catch(e){if(e.name!=='AbortError')toast('Copy this link: '+url)}},
 again:d=>{const o=O(d.v),v=V(o.vid);if(!v||v.status!=='live')return toast('This shop is not available now');if(!v.open)return toast('This shop is closed now. Please try again later.');const q={};o.lines.forEach(l=>{const i=v.items.find(i=>i.name===l.name);if(i)q[i.id]=l.q});if(!Object.keys(q).length)toast('Those services have changed. Please choose again.');else S.cart={vid:v.id,q};go('shop-'+v.id)},`);
r("if(b)A[b.dataset.a](b.dataset)});","if(!b)return;const d=b.dataset,k=!d.ok&&ASK(d);if(k)return open(`<div class=\"g\"><h2>${k[0]}</h2><p>${k[1]}</p><div class=\"r\"><button class=\"b d\" data-ok=\"1\" data-a=\"${d.a}\" data-v=\"${E(d.v)}\" data-s=\"${E(d.s)}\">${k[2]}</button><button class=\"b\" data-a=\"close\">Go back</button></div></div>`);if(d.ok)dlg.close();A[d.a](d)});");
fs.writeFileSync(file,s);
console.log('QuickSeva friendly features added',s.length);
