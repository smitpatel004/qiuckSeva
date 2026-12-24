// Builds public/index.html: the core page, then the feature and language layers.
const fs=require('fs'),path=require('path'),{execFileSync}=require('child_process');
fs.mkdirSync('public',{recursive:true});
fs.copyFileSync(path.join('site','core.html'),path.join('public','index.html'));
const q=(ring,bar)=>`<g fill="none" stroke-linecap="round"><path stroke="${ring}" stroke-width="13.5" d="M57.26 79.11A30 30 0 1 1 79.11 57.26"/><path stroke="${bar}" stroke-width="12.5" d="M56.36 56.36 81.82 81.82"/></g>`;
fs.writeFileSync(path.join('public','favicon.svg'),`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect width="100" height="100" rx="24" fill="#2f5bff"/><g transform="translate(10.5 10.5) scale(.76)">${q('#fff','#ff8a3d')}</g></svg>`);
for(const s of ['features.js','phase1.js','lang.js'])execFileSync(process.execPath,[path.join('scripts',s)],{stdio:'inherit'});
