// Gujarati and Hindi. Reads lang.txt (English|Gujarati|Hindi, one per line). Runs after features.js.
const fs=require('fs'),path=require('path');
const at=n=>[n,path.join(__dirname,n)].find(f=>fs.existsSync(f));
const file=at(path.join('public','index.html'));let s=fs.readFileSync(file,'utf8');
const r=(a,b)=>{const n=s.split(a).length-1;if(n!==1)throw Error('match '+n+': '+a.slice(0,90));s=s.split(a).join(b)};
const D={gu:{},hi:{}};let bad=0;
for(const l of fs.readFileSync(at('lang.txt'),'utf8').split('\n')){if(!l.trim())continue;const p=l.split('|');if(p.length!==3||p.some(x=>!x.trim())){bad++;console.log('skipped line: '+l);continue}D.gu[p[0].trim()]=p[1].trimEnd();D.hi[p[0].trim()]=p[2].trimEnd()}
function client(D){
 let lang='en';try{lang=localStorage.getItem('quickseva-lang')||(/^(gu|hi)\b/.exec(navigator.language)||['en'])[0]}catch{}
 if(!D[lang])lang='en';
 const pick=document.getElementById('lang');pick.value=lang;
 pick.addEventListener('change',()=>{try{localStorage.setItem('quickseva-lang',pick.value)}catch{}location.reload()});
 window.QL=x=>x;if(lang==='en')return;
 document.documentElement.lang=lang+'-IN';
 const f=document.createElement('link');f.rel='stylesheet';f.href='https://fonts.googleapis.com/css2?family=Noto+Sans+'+(lang==='gu'?'Gujarati':'Devanagari')+':wght@400;600;700;800&display=swap';document.head.append(f);
 const X=D[lang],own=k=>Object.prototype.hasOwnProperty.call(X,k);
 const PT=Object.keys(X).filter(k=>k.includes('{0}')).sort((a,b)=>b.length-a.length).map(k=>[new RegExp('^'+k.replace(/[.*+?^$()|[\]\\]/g,'\\$&').replace(/\{\d\}/g,'(.+?)')+'$'),X[k]]);
 const M='Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec'.split(' '),W='Sun Mon Tue Wed Thu Fri Sat'.split(' ');
 const day=t=>{let m=/^(\d{1,2} )?([A-Z][a-z]{2})[a-z]*( \d{4})?$/.exec(t);if(m&&(m[1]||m[3])&&M.includes(m[2]))return(m[1]||'')+new Date(2023,M.indexOf(m[2]),1).toLocaleDateString(lang,{month:'long'})+(m[3]||'');
  if(W.includes(t))return new Date(2023,0,1+W.indexOf(t)).toLocaleDateString(lang,{weekday:'short'})};
 const tr=v=>{const t=v.trim();if(!/[a-z]/i.test(t))return v;let o=own(t)?X[t]:day(t);
  if(o===undefined)for(const [re,out] of PT){const m=re.exec(t);if(m){o=out.replace(/\{(\d)\}/g,(_,i)=>tr(m[+i+1]));break}}
  if(o===undefined)for(const p of [' · ',': ',', '])if(t.includes(p)){o=t.split(p).map(tr).join(p);break}
  return o===undefined?v:v.replace(t,()=>o)};
 window.QL=tr;
 const skip=e=>!e||/^(SCRIPT|STYLE|TEXTAREA)$/.test(e.tagName)||e.closest('[translate=no]');
 const text=n=>{const e=n.parentElement;if(skip(e))return;const b=tr(n.nodeValue);if(b===n.nodeValue)return;if(e.tagName==='OPTION'&&!e.hasAttribute('value'))e.setAttribute('value',e.textContent);n.nodeValue=b};
 const attrs=e=>{if(!skip(e)||e.tagName==='TEXTAREA')for(const a of['aria-label','placeholder','title'])if(e.hasAttribute(a)){const v=e.getAttribute(a),b=tr(v);if(b!==v)e.setAttribute(a,b)}};
 const walk=n=>{if(n.nodeType===3)return text(n);if(n.nodeType!==1)return;attrs(n);n.querySelectorAll('[aria-label],[placeholder],[title]').forEach(attrs);const w=document.createTreeWalker(n,4),a=[];while(w.nextNode())a.push(w.currentNode);a.forEach(text)};
 walk(document.body);
 new MutationObserver(m=>m.forEach(x=>x.addedNodes.forEach(walk))).observe(document.body,{childList:true,subtree:true});
}
r('<button class="b" id="auth"','<select id="lang" aria-label="Language" translate="no"><option value="en">English</option><option value="gu">ગુજરાતી</option><option value="hi">हिन्दी</option></select><button class="b" id="auth"');
r('#demo{background',"#lang{width:104px;min-height:44px;padding:8px}body{font-family:'Plus Jakarta Sans','Noto Sans Gujarati','Noto Sans Devanagari',system-ui,sans-serif}html:not([lang=en-IN]) .hero h1{line-height:1.25}@media(max-width:620px){#lang{margin-left:auto;width:92px}#auth{margin-left:0}header .w{gap:8px}header .b{padding-inline:12px}}\n#demo{background");
r('<script src="https://cdn.jsdelivr.net/npm/@supabase','<script>('+client+')('+JSON.stringify(D).replace(/</g,'\\u003c')+')</script>\n<script src="https://cdn.jsdelivr.net/npm/@supabase');
r('C[SY[sym][1]].toLowerCase()','C[SY[sym][1]]');
r("i.name+' '+C[i.cat])","i.name+' '+C[i.cat]+' '+QL(C[i.cat])+' '+QL(i.name))");
r("(v.name+' '+v.area+' '","(v.name+' '+v.area+' '+QL(v.area)+' '");
r('x.body?`<p>${E(x.body)}</p>`','x.body?`<p translate="no">${E(x.body)}</p>`');
r('<p>${E(o.name)}, ${E(o.phone)}<br>','<p translate="no">${E(o.name)}, ${E(o.phone)}<br>');
fs.writeFileSync(file,s);
console.log('QuickSeva languages added: '+Object.keys(D.gu).length+' phrases, '+bad+' skipped');
