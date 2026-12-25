import fs from 'node:fs';
const url=(process.env.SUPABASE_URL||'').trim().replace(/\/$/,'');
const key=(process.env.SUPABASE_PUBLISHABLE_KEY||'').trim();
console.log('SUPABASE_URL: '+(url?'OK':'MISSING'));console.log('SUPABASE_PUBLISHABLE_KEY: '+(key?'OK':'MISSING'));
if(process.env.VERCEL==='1'&&(!url||!key))throw Error('MCMS: thiếu biến môi trường Production.');
if((url&&!/^https:\/\/[a-z0-9-]+\.supabase\.co$/i.test(url))||(key&&!key.startsWith('sb_publishable_')&&!key.startsWith('eyJ')))throw Error('Kiểm tra URL và publishable/anon key.');
if(key.startsWith('eyJ')){let p;try{p=JSON.parse(Buffer.from(key.split('.')[1],'base64url').toString())}catch{}if(p?.role!=='anon')throw Error('Chỉ chấp nhận anon key; không dùng service_role.');}
let html=fs.readFileSync('src/index.template.html','utf8');const logo='data:image/webp;base64,'+fs.readFileSync('branding/logo.webp').toString('base64');
const config=JSON.stringify({url,key}).replace(/</g,'\\u003c');
const cloud=fs.readFileSync('src/cloud.js','utf8').replace('__CLOUD_CONFIG__',()=>config);
html=html.replaceAll('__LOGO__',logo).replace('__CLOUD_ADAPTER__',()=>cloud).replace('__V3_FEATURES__',()=>fs.readFileSync('src/v3.js','utf8')).replace('__V4_FEATURES__',()=>fs.readFileSync('src/v4.js','utf8')).replace('__V5_FEATURES__',()=>fs.readFileSync('src/v5.js','utf8')).replace('__V6_FEATURES__',()=>fs.readFileSync('src/v6.js','utf8')).replace('__V7_FEATURES__',()=>fs.readFileSync('src/v7.js','utf8')).replace('__V8_FEATURES__',()=>fs.readFileSync('src/v8.js','utf8')).replace('__V9_FEATURES__',()=>fs.readFileSync('src/v9.js','utf8')).replace('__V10_FEATURES__',()=>fs.readFileSync('src/v10.js','utf8')).replace('__V11_FEATURES__',()=>fs.readFileSync('src/v11.js','utf8')).replace('__V11_CSS__',()=>fs.readFileSync('src/v11.css','utf8'));
fs.rmSync('dist',{recursive:true,force:true});fs.mkdirSync('dist',{recursive:true});fs.cpSync('public','dist',{recursive:true});for(const f of ['report-template.js','report-logic.js'])fs.copyFileSync('src/'+f,'dist/'+f);if(fs.existsSync('node_modules/jsqr/dist/jsQR.js'))fs.copyFileSync('node_modules/jsqr/dist/jsQR.js','dist/jsQR.js');else if(process.env.VERCEL==='1')throw Error('Thiếu jsQR. Kiểm tra npm install và package-lock.json.');fs.writeFileSync('dist/index.html',html);console.log('Built dist/index.html; mode: '+(url&&key?'online configured':'setup required'));
