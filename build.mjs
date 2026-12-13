import fs from 'node:fs';

const url = (process.env.SUPABASE_URL || '').trim().replace(/\/$/, '');
const key = (process.env.SUPABASE_PUBLISHABLE_KEY || '').trim();

console.log('SUPABASE_URL: ' + (url ? 'OK' : 'MISSING'));
console.log('SUPABASE_PUBLISHABLE_KEY: ' + (key ? 'OK' : 'MISSING'));

if (process.env.VERCEL === '1' && (!url || !key)) {
  const missing = [
    !url ? 'SUPABASE_URL' : null,
    !key ? 'SUPABASE_PUBLISHABLE_KEY' : null
  ].filter(Boolean);

  throw Error('MCMS: Missing environment variables: ' + missing.join(', '));
}

if (
  (url && !/^https:\/\/[a-z0-9-]+\.supabase\.co$/i.test(url)) ||
  (key && !key.startsWith('sb_publishable_') && !key.startsWith('eyJ'))
) {
  throw Error('Kiem tra URL va Publishable Key.');
}

if (key.startsWith('eyJ')) {
  let p;
  try {
    p = JSON.parse(
      Buffer.from(key.split('.')[1], 'base64url').toString()
    );
  } catch {}

  if (p?.role !== 'anon') {
    throw Error('Chi chap nhan anon key; khong dung service_role.');
  }
}

let html = fs.readFileSync('src/index.template.html', 'utf8');

const logo = 'data:image/webp;base64,' +
  fs.readFileSync('branding/logo.webp').toString('base64');

const config = JSON.stringify({ url, key }).replace(/</g, '\\u003c');

const cloud = fs.readFileSync('src/cloud.js', 'utf8')
  .replace('__CLOUD_CONFIG__', () => config);

html = html
  .replaceAll('__LOGO__', logo)
  .replace('__CLOUD_ADAPTER__', () => cloud);

fs.mkdirSync('dist', { recursive: true });
fs.writeFileSync('dist/index.html', html);

console.log(
  'Built dist/index.html; mode: ' +
  (url && key ? 'online configured' : 'setup required')
);
