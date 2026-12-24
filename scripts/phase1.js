// Phase 1 booking outcomes: Not fixable, waiting for a part, can't come, no-shows,
// expiry, slot limits and visit fees. Applies scripts/phase1.patches after features.js.
// Each patch is a FIND block and a REPLACE block; every FIND must appear exactly once.
const fs=require('fs'),path=require('path');
const file=path.join('public','index.html');
let s=fs.readFileSync(file,'utf8');
const src=fs.readFileSync(path.join(__dirname,'phase1.patches'),'utf8');
const re=/^@@@ FIND\n([\s\S]*?)\n@@@ REPLACE\n([\s\S]*?)\n@@@ END$/gm;
let m,n=0;
while((m=re.exec(src))){
 const [,a,b]=m,c=s.split(a).length-1;
 if(c!==1)throw Error('phase1 patch '+(n+1)+' matched '+c+' times: '+a.slice(0,80));
 s=s.split(a).join(b);n++;
}
if(!n)throw Error('no phase1 patches found');
fs.writeFileSync(file,s);
console.log('QuickSeva phase 1 added: '+n+' changes');
