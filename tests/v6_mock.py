# Browser integration tests; all server responses mocked. Never connects to a real project.
import pathlib, os
from playwright.sync_api import sync_playwright
root=pathlib.Path(__file__).resolve().parents[1]
mock=r'''
if(!crypto.randomUUID)crypto.randomUUID=()=> '00000000-0000-4000-8000-000000000099';window._local=new Map();Object.defineProperty(window,'localStorage',{value:{getItem(k){return window._local.get(k)||null},setItem(k,v){window._local.set(k,v)},removeItem(k){window._local.delete(k)}}});window.realFetch=window.fetch.bind(window);window.rev=0;window.calls=[];window.state=null;window.reads={};window.failMode='';
Object.defineProperty(window,'sessionStorage',{value:{getItem(){return null},setItem(){},removeItem(){}}});
window.fetch=async(url,o={})=>{
  url=String(url);if(!url.startsWith('https://mcms-test.supabase.co')&&!url.endsWith('/api/finance-delete')&&!url.endsWith('/api/admin')&&!url.endsWith('/api/push'))return window.realFetch(url,o);
  let a=JSON.parse(o.body||'{}'),r=(o.headers?.Authorization||'').replace('Bearer ','')||'guest';
  const resp=(d,status=200)=>new Response(JSON.stringify(d),{status,headers:{'Content-Type':'application/json'}});
  if(!window.state){window.state=initial();state.members[0].departments=['d0'];state.members[1].departments=['d0'];}
  const projection=()=>{let d=structuredClone(state);let read=reads[r]||[];let fin={opening:state.settings.openingCash+state.settings.openingBank,income:0,expense:0};state.finance.filter(x=>x.status==='Đã duyệt').forEach(x=>fin[x.type==='Thu'?'income':'expense']+=x.amount);fin.balance=fin.opening+fin.income-fin.expense;
  d._vip={members:state.members.length,activeMembers:state.members.length,departments:state.departments.length,equipment:state.equipment.reduce((a,x)=>a+x.quantity,0),equipmentAvailable:state.equipment.map(x=>({id:x.id,available:x.status==='Sẵn sàng'?x.quantity:0})),borrowed:1,equipmentValue:state.equipment.reduce((a,x)=>a+x.quantity*x.price,0),activities:state.activities.length,products:state.products.length,finance:fin,unread:state.announcements.filter(x=>!read.includes(x.id)).map(x=>x.id)};
  if(r==='guest'){for(let k of ['members','applications','equipment','loans','maintenance','registrations','tasks','finance','audit'])d[k]=[];delete d._vip;d.settings.openingCash=0;d.settings.openingBank=0;}
  if(['member','manager'].includes(r)){let ids=r==='member'?['m0']:['m0','m1'];d.members=d.members.filter(x=>ids.includes(x.id));for(let k of ['loans','registrations','tasks','awards'])d[k]=d[k].filter(x=>ids.includes(x.member));d.finance=[];d.audit=[];d.settings.openingCash=0;d.settings.openingBank=0;d.applications=[];d.maintenance=[];}if(r==='leader')d.audit=[];
  return {role:r,revision:rev,data:d,member_id:r==='guest'?null:'m0',department_id:r==='manager'?'d0':null};};
  calls.push({url,a:{...a,password:a.password?'[redacted]':undefined},r});
  if(url.includes('/auth/v1/token')){if(failMode==='bad')return resp({message:'Invalid login credentials',error_code:'invalid_credentials'},400);if(failMode==='network')throw new TypeError('Failed to fetch');return resp({access_token:a.email?.split('@')[0]||r,refresh_token:'fake',expires_at:9999999999});}
  if(url.includes('/auth/v1/user'))return resp({id:r,email:r+'@example.com',factors:[]});
  if(url.includes('/auth/v1/logout'))return resp({});
  if(url.endsWith('/mcms_read'))return resp(projection());
  if(url.endsWith('/mcms_v6_chat_directory'))return resp([{id:'00000000-0000-4000-8000-000000000002',name:'Thành viên thử'}]);
  if(url.endsWith('/mcms_v6_chat_read'))return resp(window.chatMessages||[]);
  if(url.endsWith('/mcms_v6_chat_send')){window.chatMessages=window.chatMessages||[];window.chatMessages.push({id:window.chatMessages.length+1,sender:'admin',sender_name:'Admin',body:a.p_body,created_at:new Date().toISOString()});return resp(window.chatMessages.length);}
  if(url.endsWith('/mcms_v5_login_log'))return resp(null);
  if(url.endsWith('/mcms_v5_accounts'))return resp([{id:'00000000-0000-4000-8000-000000000001',email:'admin@example.com',role:'admin',disabled:false},{id:'00000000-0000-4000-8000-000000000002',email:'member@example.com',role:'member',member_id:'m0',disabled:false}]);
  if(url.endsWith('/mcms_v5_snapshots'))return resp([{id:'00000000-0000-4000-8000-000000000003',reason:'Test',count:3,opening:2000000,created_at:'2026-12-14T00:00:00Z'}]);
  if(url.endsWith('/mcms_write')){let n=a.p_data;let old=state.activities;state=structuredClone(n);delete state._vip;for(const x of state.activities){const o=old.find(v=>v.id===x.id);if(!o||o.start!==x.start||o.location!==x.location)state.announcements.unshift({id:'auto-'+x.id,code:'TBao-9000',name:'Cập nhật lịch: '+x.name,date:'2026-12-14',note:'Lịch đã thay đổi',public:'Không',activity:x.id});}rev++;return resp(projection());}
  if(url.endsWith('/mcms_v4_finance')){if(!['admin','leader'].includes(r))return resp({message:'Không có quyền'},403);let row={...a.p_entry,fund:'Tài khoản',status:'Đã duyệt'};if(a.p_id){let i=state.finance.findIndex(x=>x.id===a.p_id);state.finance[i]={...state.finance[i],...row}}else state.finance.unshift({id:'fnew',code:'TC-0006',...row});rev++;return resp(projection());}
  if(url.endsWith('/api/admin')){if(a.password!=='correct-password')return resp({message:'Mật khẩu xác nhận không đúng'},401);if(a.action==='finance_reset'){state.finance=[];state.settings.openingCash=state.settings.openingBank=0;rev++;}return resp({ok:true});}
  if(url.endsWith('/api/push'))return resp({sent:0,attempted:0});
  if(url.endsWith('/api/finance-delete')){if(a.password!=='correct-password')return resp({message:'Mật khẩu xác nhận không đúng'},401);state.finance=state.finance.filter(x=>x.id!==a.id);rev++;return resp({ok:true});}
  if(url.endsWith('/mcms_v4_mark_read')){reads[r]=a.p_id?[...(reads[r]||[]),a.p_id]:state.announcements.map(x=>x.id);return resp(projection());}
  if(url.endsWith('/mcms_v4_notice_status'))return resp([{name:'Tài khoản A',read:false},{name:'Tài khoản B',read:true,read_at:'2026-12-14T00:00:00Z'}]);
  if(url.endsWith('/mcms_v4_history'))return resp([]);
  if(url.endsWith('/mcms_v3_issue_qr'))return resp({token:'12345678-1234-1234-1234-123456789abc',expires_at:new Date(Date.now()+600000).toISOString()});
  if(url.endsWith('/mcms_v3_self')){let k=a.p_kind==='loan'?'loans':'registrations';state[k].unshift({id:'new'+(++rev),code:'NEW',member:'m0',equipment:a.p_target,activity:a.p_target,start:a.p_start,end:a.p_end,quantity:a.p_quantity,status:'Chờ duyệt'});return resp(projection());}
  if(url.endsWith('/mcms_v3_redeem_qr')){rev++;return resp(projection());}
  if(url.endsWith('/mcms_v3_reports'))return resp([{kind:'month',period_start:'2026-11-01',period_end:'2026-11-30',generated_at:'2026-12-01',source_revision:1,summary:{'Hoạt động trong kỳ':3}}]);
  return resp({message:'Unexpected URL'},400);
};'''
with sync_playwright() as p:
 b=p.chromium.launch(executable_path=os.getenv('CHROMIUM_PATH','/usr/bin/chromium'),headless=True,args=['--no-sandbox'])
 page=b.new_page(viewport={'width':1280,'height':900});page.set_default_timeout(5000); errors=[];page.on('pageerror',lambda e:(errors.append(str(e)),print('JS ERROR',e)))
 html=(root/'dist/index.html').read_text().replace('<script src="/qr.js"></script>','<script>'+(root/'public/qr.js').read_text()+'</script>').replace('<head>','<head><script>'+mock+'</script>',1)
 page.route('https://mcms-test.example/**',lambda route:route.fulfill(status=200,content_type='text/html',body=html) if route.request.is_navigation_request() else route.fulfill(status=404,body=''))
 page.set_content(html,wait_until='load');page.get_by_role('button',name='Đăng nhập',exact=True).click();page.locator('[name=email]').fill('admin@example.com');page.locator('[name=password]').fill('dummy-password');page.get_by_role('button',name='Đăng nhập',exact=True).click();page.wait_for_function("role==='admin'");print('PASS login')
 page.evaluate('stopSync();session=null;v6Meta=null;calls=[];startCloud()');page.wait_for_function("role==='admin'");assert page.evaluate("calls.every(x=>!x.url.includes('grant_type=password'))");print('PASS reopen session without password')
 page.evaluate("go('chat')");page.locator('#v6-peer option').last.wait_for(state='attached');page.locator('#v6-message').fill('Trao đổi công việc <b>an toàn</b>');page.get_by_role('button',name='Gửi tin nhắn').click();page.locator('#v6-messages').get_by_text('Trao đổi công việc <b>an toàn</b>',exact=True).wait_for();assert page.locator('#v6-messages b').count()==1;print('PASS group chat send and escape HTML')
 page.locator('#v6-peer').select_option('00000000-0000-4000-8000-000000000002');page.locator('#v6-message').fill('Tin nhắn riêng');page.get_by_role('button',name='Gửi tin nhắn').click();page.wait_for_function("calls.some(x=>x.url.endsWith('mcms_v6_chat_send')&&x.a.p_peer==='00000000-0000-4000-8000-000000000002')");print('PASS direct chat request')
 page.screenshot(path=str(root/'preview-chat.png'))
 page.evaluate("go('tasks');edit('tasks')");assert page.locator('[name=activity]').count()==1;assert not page.locator('[name=activity]').evaluate('(e)=>e.required');page.evaluate("validate('tasks',{member:'m0',activity:''},'');closeModal();go('reports')");assert page.get_by_text('Trợ lý AI báo cáo',exact=True).count()==0;print('PASS independent tasks and AI removed')
 page.evaluate("go('qr');window.BarcodeDetector=class{static async getSupportedFormats(){return ['qr_code']}async detect(){return [{rawValue:'12345678-1234-1234-1234-123456789abc'}]}};Object.defineProperty(navigator,'mediaDevices',{value:{getUserMedia:async()=>{const c=document.createElement('canvas');c.width=100;c.height=100;const ctx=c.getContext('2d');ctx.fillRect(0,0,100,100);setInterval(()=>ctx.fillRect(0,0,100,100),100);return c.captureStream(10)}}})");page.get_by_role('button',name='Mở camera',exact=True).click();page.wait_for_function("document.querySelector('[name=qr]').value==='12345678-1234-1234-1234-123456789abc'");assert page.evaluate('v6Camera===null');print('PASS camera flow with mock detector and stream stopped')
 page.evaluate("v6Meta.start=Date.now()-18*3600000;v6Tick()");page.get_by_text('Phiên đã hết 18 giờ. Vui lòng đăng nhập lại.',exact=True).wait_for();assert page.evaluate('session===null');assert page.evaluate('localStorage.getItem(V6_KEY)===null');print('PASS 18 hour logout')
 assert not errors,errors;b.close()
