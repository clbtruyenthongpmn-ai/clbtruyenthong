import test from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import fs from 'node:fs';
const run=(url,key)=>spawnSync(process.execPath,['build.mjs'],{encoding:'utf8',env:{...process.env,SUPABASE_URL:url,SUPABASE_PUBLISHABLE_KEY:key}});
test('build with no secrets, safe setup-required screen',()=>{assert.equal(run('','').status,0);let h=fs.readFileSync('dist/index.html','utf8');assert.ok(h.includes('const CONFIG={"url":"","key":""}'));assert.ok(!h.includes('__CLOUD_ADAPTER__'));assert.ok(!h.includes('__LOGO__'))});
test('build with public configuration',()=>{assert.equal(run('https://mcms-test.supabase.co','sb_publishable_test').status,0);let h=fs.readFileSync('dist/index.html','utf8');assert.ok(h.includes('https://mcms-test.supabase.co'));assert.ok(h.includes('sb_publishable_test'))});
test('reject secret and invalid URL',()=>{assert.notEqual(run('https://mcms-test.supabase.co','sb_secret_test').status,0);assert.notEqual(run('https://invalid.test','sb_publishable_test').status,0);const fake='eyJ.'+Buffer.from(JSON.stringify({role:'service_role'})).toString('base64url')+'.fake';assert.notEqual(run('https://mcms-test.supabase.co',fake).status,0)});
test('server-only secret never embedded in HTML',()=>{const r=spawnSync(process.execPath,['build.mjs'],{encoding:'utf8',env:{...process.env,SUPABASE_URL:'https://mcms-test.supabase.co',SUPABASE_PUBLISHABLE_KEY:'sb_publishable_test',SUPABASE_SECRET_KEY:'sb_secret_do_not_embed'}});assert.equal(r.status,0);assert.ok(!fs.readFileSync('dist/index.html','utf8').includes('sb_secret_do_not_embed'))});
