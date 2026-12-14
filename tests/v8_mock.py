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
  if(url.endsWith('/mcms_v7_workspace'))return resp({self:r,unread:window.unreadMock||{group:2},directory:[{id:'00000000-0000-4000-8000-000000000002',name:'Thành viên thử',online:true}],preview:window.chatMessages||[],drive:window.driveMock||''});
  if(url.endsWith('/mcms_v7_sessions'))return resp([{id:'00000000-0000-4000-8000-000000000011',created_at:new Date().toISOString(),user_agent:'Thiết bị thử hiện tại',is_current:true},...(!window.revokedMock?[{id:'00000000-0000-4000-8000-000000000012',created_at:new Date().toISOString(),user_agent:'Thiết bị thử khác',is_current:false}]:[])]);
  if(url.endsWith('/mcms_v7_revoke_session')){window.revokedMock=true;return resp(null)}
  if(url.endsWith('/mcms_v7_drive_set')){window.driveMock=a.p_url;return resp(null)}
  if(url.endsWith('/mcms_v8_chat_read')||url.endsWith('/mcms_v7_chat_read'))return resp((window.chatMessages||[]).filter(x=>(x.peer||null)===(a.p_peer||null)&&(!a.p_before||x.id<a.p_before)));
  if(url.endsWith('/mcms_v7_chat_send')){window.chatMessages=window.chatMessages||[];let q=chatMessages.find(x=>x.id===a.p_reply);chatMessages.push({id:chatMessages.length+1,sender:r,sender_name:'Admin thử',body:a.p_body,created_at:new Date().toISOString(),peer:a.p_peer,reply_to:a.p_reply,reply_body:q?.body});return resp(chatMessages.length);}
  if(url.endsWith('/mcms_v8_doc_quota'))return resp({used:0,limit:10485760,file_limit:524288});
  if(url.endsWith('/mcms_v8_doc_send')){window.chatMessages=window.chatMessages||[];window.docs=window.docs||{};const id=chatMessages.length+1;docs[id]={name:a.p_filename,mime:a.p_mime,base64:a.p_base64};chatMessages.push({id,sender:r,sender_name:'Admin thử',body:'Văn bản: '+a.p_filename,created_at:new Date().toISOString(),peer:a.p_peer,document:{name:a.p_filename,mime:a.p_mime,size:atob(a.p_base64).length}});return resp(id);}
  if(url.endsWith('/mcms_v8_doc_get'))return resp(docs[a.p_id]);
  if(url.endsWith('/mcms_v8_chat_pin')){chatMessages.find(x=>x.id===a.p_id).pinned=a.p_pin;return resp(null)}
  if(url.endsWith('/mcms_v8_chat_search'))return resp((window.chatMessages||[]).filter(x=>(!a.p_pinned||x.pinned)&&x.body.includes(a.p_query||'')));
  if(url.endsWith('/mcms_v8_resources_read'))return resp(window.resources||[]);
  if(url.endsWith('/mcms_v8_resource_save')){window.resources=window.resources||[];if(a.p_delete)window.resources=resources.filter(x=>x.id!==a.p_delete);else resources.push({id:'res1',category:a.p_category,title:a.p_title,url:a.p_url,reference_id:a.p_reference});return resp(null)}
  if(url.endsWith('/mcms_v8_task_reviews'))return resp([]);
  if(url.endsWith('/mcms_v8_quality_summary'))return resp([{member_id:'m0',rated:1,points:5,average:5}]);
  if(url.endsWith('/mcms_v8_task_review')){let t=state.tasks.find(x=>x.id===a.p_id);t.status=a.p_accept?'Hoàn thành':'Đang thực hiện';t.progress=a.p_accept?100:80;rev++;return resp(projection())}
  if(url.endsWith('/mcms_v7_chat_mark')){window.unreadMock={};return resp(null)}
  if(url.endsWith('/mcms_v7_chat_recall')){let x=chatMessages.find(x=>x.id===a.p_id);x.body='Tin nhắn đã thu hồi';x.recalled_at=new Date().toISOString();for(let t of chatMessages)if(t.reply_to===x.id)t.reply_body=x.body;return resp(null)}
  if(url.endsWith('/mcms_v7_assign')){a.p_members.forEach(m=>state.tasks.push({id:crypto.randomUUID(),code:'NV-'+(++state.seq.tasks),member:m,name:a.p_name,deadline:a.p_deadline,priority:a.p_priority,activity:a.p_activity,note:a.p_note,progress:0,status:'Chưa thực hiện'}));rev++;return resp(projection());}
  if(url.endsWith('/mcms_v7_attendance_issue'))return resp({token:'12345678-1234-1234-1234-123456789abc',expires_at:new Date(Date.now()+120000).toISOString()});
  if(url.endsWith('/mcms_v7_attendance_scan')){rev++;return resp({...projection(),attendee:'Thành viên thử'});}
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
 b=p.chromium.launch(executable_path=os.getenv('CHROMIUM_PATH','/usr/bin/chromium'),headless=True,args=['--no-sandbox']);page=b.new_page(viewport={'width':1440,'height':1000},accept_downloads=True);page.set_default_timeout(7000);errors=[];page.on('pageerror',lambda e:(errors.append(str(e)),print('JS ERROR',e)));page.on('dialog',lambda d:d.accept())
 html=(root/'dist/index.html').read_text().replace('<head>','<head><script>'+mock+'</script>',1)
 def route(r):
  from urllib.parse import urlsplit
  path=urlsplit(r.request.url).path
  if path=='/':return r.fulfill(status=200,content_type='text/html',body=html)
  f=root/'dist'/path.lstrip('/')
  if f.is_file():return r.fulfill(status=200,content_type='application/javascript' if f.suffix=='.js' else 'application/octet-stream',body=f.read_bytes())
  return r.fulfill(status=404,body='')
 import base64
 for name in ['report-logic.js','report-template.js']:
  html=html.replace('/'+name,'data:text/javascript;base64,'+base64.b64encode((root/'dist'/name).read_bytes()).decode())
 page.set_content(html,wait_until='load');page.get_by_role('button',name='Đăng nhập',exact=True).click();page.locator('[name=email]').fill('admin@example.com');page.locator('[name=password]').fill('dummy-password');page.get_by_role('button',name='Đăng nhập',exact=True).click();page.wait_for_function("role==='admin'&&v7Work!==null");print('PASS login dashboard')
 page.evaluate("go('chat')");page.wait_for_function('!v6ChatBusy');page.locator('#v6-message').fill('Văn bản thử');page.get_by_role('button',name='Gửi tin nhắn',exact=True).click();page.locator('#v6-messages').get_by_text('Văn bản thử',exact=True).wait_for();page.get_by_role('button',name='Ghim',exact=True).click();page.get_by_role('button',name='Bỏ ghim',exact=True).wait_for();print('PASS chat and pin')
 page.get_by_role('button',name='Gửi văn bản',exact=True).click();page.locator('#dialog input[type=file]').set_input_files({'name':'test.txt','mimeType':'text/plain','buffer':b'hello MCMS'});page.locator('#dialog').get_by_role('button',name='Gửi văn bản',exact=True).click();page.get_by_role('button',name='Tải test.txt (1 KiB)',exact=True).wait_for();
 with page.expect_download() as d:page.get_by_role('button',name='Tải test.txt (1 KiB)',exact=True).click()
 assert pathlib.Path(d.value.path()).read_bytes()==b'hello MCMS';print('PASS small document send/download')
 page.get_by_role('button',name='Gửi văn bản',exact=True).click();page.locator('#dialog input[type=file]').set_input_files({'name':'large.txt','mimeType':'text/plain','buffer':b'x'*524289});page.locator('#dialog').get_by_role('button',name='Gửi văn bản',exact=True).click();assert page.evaluate("calls.filter(x=>x.url.endsWith('mcms_v8_doc_send')).length===1");page.evaluate('closeModal()');print('PASS file limit client')
 page.get_by_role('button',name='Tìm tin nhắn',exact=True).click();page.locator('#dialog [name=q]').fill('Văn bản');page.locator('#dialog').get_by_role('button',name='Tìm',exact=True).click();page.locator('#v8-results').get_by_text('Văn bản thử',exact=True).wait_for();page.evaluate('closeModal()');page.screenshot(path=str(root/'preview-chat-v8.png'));print('PASS chat search')
 page.evaluate("go('dashboard');v8Resources()");page.get_by_role('button',name='Thêm liên kết',exact=True).click();page.locator('#dialog [name=title]').fill('Tài liệu thử');page.locator('#dialog [name=url]').fill('https://drive.google.com/file/d/EXAMPLE/view');page.locator('#dialog').get_by_role('button',name='Lưu',exact=True).click();page.get_by_text('Văn bản · Tài liệu thử',exact=True).wait_for();page.evaluate('closeModal()');print('PASS resource catalog')
 page.evaluate("go('tasks');state.tasks[0].status='Chờ duyệt';state.tasks[0].link='https://drive.google.com/file/d/EXAMPLE/view';db.tasks[0].status='Chờ duyệt';v8ReviewForm(db.tasks[0].id)");page.locator('#dialog [name=note]').fill('Sản phẩm đạt yêu cầu');page.get_by_role('button',name='Lưu kết quả',exact=True).click();page.wait_for_function("db.tasks[0].status==='Hoàn thành'");print('PASS task review')
 page.evaluate("go('reports');v8ReportForm()");page.locator('#dialog [name=to]').fill('2026-12-14');page.locator('#dialog [name=signDate]').fill('2026-12-14');page.locator('#dialog [name=number]').fill('02');page.get_by_role('button',name='Tạo dự thảo',exact=True).click();page.get_by_role('heading',name='Dự thảo báo cáo').wait_for();page.locator('#dialog [name=ADVANTAGE]').fill('Nội dung kiểm thử & rà soát');page.screenshot(path=str(root/'preview-report-v8.png'))
 with page.expect_download() as d:page.get_by_role('button',name='Xuất Word DOCX',exact=True).click()
 import zipfile
 with zipfile.ZipFile(d.value.path()) as z:
  x=z.read('word/document.xml').decode();assert 'Nội dung kiểm thử &amp; rà soát' in x and '[[MCMS_' not in x
 print('PASS actual browser Word export')
 page.evaluate("go('dashboard');v8Theme()");assert page.evaluate("document.body.classList.contains('dark')");page.evaluate('render()');assert page.evaluate("document.body.classList.contains('dark')");page.evaluate('v8Theme()');page.screenshot(path=str(root/'preview-dashboard-v8.png'),full_page=True);print('PASS theme and dashboard')
 assert not errors,errors;b.close()
