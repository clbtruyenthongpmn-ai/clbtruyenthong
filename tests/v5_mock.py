# Browser integration tests; all server responses mocked. Never connects to a real project.
import pathlib, os
from playwright.sync_api import sync_playwright
root=pathlib.Path(__file__).resolve().parents[1]
mock=r'''
window.realFetch=window.fetch.bind(window);window.rev=0;window.calls=[];window.state=null;window.reads={};window.failMode='';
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
 page=b.new_page(viewport={'width':1440,'height':900},accept_downloads=True)
 errors=[];page.on('pageerror',lambda e:errors.append(str(e)))
 html=(root/'dist/index.html').read_text().replace('<script src="/qr.js"></script>','<script>'+(root/'public/qr.js').read_text()+'</script>').replace('<head>','<head><script>'+mock+'</script>',1)
 page.set_content(html,wait_until='load');page.get_by_role('button',name='Đăng nhập',exact=True).wait_for()
 def fill_login(r):
  page.locator('[name=email]').fill(r+'@example.com');page.locator('[name=password]').fill('dummy-password');page.get_by_role('button',name='Đăng nhập',exact=True).click()
 def login(r):
  page.get_by_role('button',name='Đăng nhập',exact=True).click();fill_login(r);page.get_by_role('heading',name='Xin chào,',exact=False).wait_for()
 def logout():
  page.get_by_role('button',name='Đăng xuất').click();page.get_by_role('button',name='Đăng nhập',exact=True).wait_for()
 login('admin');assert page.locator('.vip-balance').inner_text()=='4.300.000 ₫';assert page.get_by_text('Nhịp độ hoạt động',exact=True).count()==0;page.wait_for_timeout(700);page.evaluate("document.getElementById('toast').classList.remove('show')");page.screenshot(path=str(root/'dashboard-admin.png'),full_page=True);print('PASS admin dashboard')
 page.evaluate("go('settings')");page.get_by_text('member@example.com',exact=True).wait_for();page.get_by_role('button',name='Tạo tài khoản',exact=True).click();assert page.locator('[name=member]').evaluate('(e)=>e.required');assert page.locator('#v5-dept').is_hidden();page.screenshot(path=str(root/'preview-account.png'));page.locator('[name=role]').select_option('manager');assert page.locator('#v5-dept').is_visible();page.evaluate('closeModal()');print('PASS v5 account form scope requirements')
 page.evaluate("go('finance')");page.get_by_role('button',name='Bản sao sổ',exact=True).click();page.get_by_text('Test',exact=True).wait_for();page.evaluate('closeModal()');print('PASS v5 finance snapshot list')
 page.evaluate("go('activities');db.activities[0].location='Địa điểm kiểm thử';cloudCommit('Đổi lịch','Test')");page.wait_for_function("rows('announcements').some(n=>n.name.startsWith('Cập nhật lịch:'))");page.evaluate("go('announcements');viewNotice(rows('announcements')[0].id)");page.get_by_role('button',name='Xem lịch hoạt động',exact=True).wait_for();page.screenshot(path=str(root/'preview-schedule-notice.png'));page.get_by_role('button',name='Xem lịch hoạt động',exact=True).click();page.wait_for_function("page==='activities'");page.evaluate('closeModal()');print('PASS schedule notice link (mocked database notice)')
 # mark mock extra notice as read for existing member tests, remove before legacy assertions
 page.evaluate("state.announcements=state.announcements.filter(n=>!n.id.startsWith('auto-'));db=structuredClone(state)")

 logout();login('leader');page.evaluate("go('finance')");page.get_by_role('button',name='Thêm thu',exact=True).click();page.locator('[name=name]').fill('Thu kiểm thử');page.locator('[name=amount]').fill('500000');page.get_by_role('button',name='Lưu giao dịch').click();page.get_by_text('Đã ghi sổ kinh phí.',exact=True).wait_for();assert page.evaluate('totals().balance')==4800000
 row=page.locator('tr').filter(has_text='Thu kiểm thử');row.get_by_role('button',name='Sửa',exact=True).click();page.locator('[name=amount]').fill('600000');page.locator('[name=reason]').fill('Sửa số tiền');page.get_by_role('button',name='Lưu giao dịch').click();page.wait_for_function('totals().balance===4900000');assert page.evaluate('totals().balance')==4900000;print('PASS leader create and update finance (mock)')
 row=page.locator('tr').filter(has_text='Thu kiểm thử');row.get_by_role('button',name='Xóa',exact=True).click();page.locator('[name=reason]').fill('Thử xóa');page.locator('[name=password]').fill('wrong');page.get_by_role('button',name='Xác nhận xóa').click();page.get_by_text('Mật khẩu xác nhận không đúng',exact=True).wait_for();assert page.evaluate('totals().balance')==4900000
 page.locator('[name=password]').fill('correct-password');page.get_by_role('button',name='Xác nhận xóa').click();page.wait_for_function('totals().balance===4300000');print('PASS delete confirmation and reject wrong password (mock)')
 page.evaluate("go('announcements')");page.get_by_role('button',name='Ai chưa đọc',exact=True).first.click();page.get_by_text('1/2 tài khoản chưa đọc.',exact=False).wait_for();page.evaluate('closeModal()');print('PASS staff unread report')
 logout();login('member');assert page.evaluate('rows("members").length')==1;assert page.evaluate('rows("finance").length')==0;assert page.locator('.vip-balance').inner_text()=='4.300.000 ₫';assert page.evaluate('allowed("finance")')==False;page.wait_for_timeout(700);page.evaluate("document.getElementById('toast').classList.remove('show')");page.screenshot(path=str(root/'dashboard-member.png'),full_page=True);print('PASS member aggregate-only dashboard')
 page.evaluate("go('announcements')");page.get_by_role('button',name='Đọc',exact=True).first.click();page.get_by_role('button',name='Đã đọc',exact=True).click();page.wait_for_function('noticeCount()===0');print('PASS unread count and receipt')
 page.evaluate("go('equipment')");page.get_by_role('button',name='Đăng ký mượn',exact=True).first.click();page.get_by_role('button',name='Gửi yêu cầu').click();page.get_by_text('Đã gửi yêu cầu mượn.').wait_for();page.evaluate("go('qr')");page.locator('[name=qr]').fill('12345678-1234-1234-1234-123456789abc');page.get_by_role('button',name='Xác nhận QR').click();page.get_by_text('Đã xác nhận QR thành công.').wait_for();print('PASS retained loan and QR')
 page.set_viewport_size({'width':390,'height':844});page.evaluate("go('dashboard')");assert page.evaluate('document.documentElement.scrollWidth <= innerWidth+2');page.wait_for_timeout(700);page.evaluate("document.getElementById('toast').classList.remove('show')");page.screenshot(path=str(root/'dashboard-mobile.png'),full_page=True);print('PASS mobile 390px')
 logout();page.get_by_role('button',name='Đăng nhập',exact=True).click();page.evaluate("failMode='bad'");fill_login('admin');page.get_by_text('Email hoặc mật khẩu không hợp lệ',exact=True).wait_for();assert page.locator('[name=email]').input_value()=='admin@example.com';assert page.locator('[name=password]').input_value()=='';page.evaluate("failMode='network'");fill_login('admin');page.get_by_text('Không thể kết nối máy chủ',exact=True).wait_for();print('PASS login credentials and network diagnosis')
 assert not errors,errors;print('PASS no JS errors');b.close()
