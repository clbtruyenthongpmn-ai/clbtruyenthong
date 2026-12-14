# Browser integration tests using mocked RPC only; not a test of actual SQL authorization.
import pathlib, os
from playwright.sync_api import sync_playwright
root=pathlib.Path(__file__).resolve().parents[1]
with sync_playwright() as p:
 b=p.chromium.launch(executable_path=os.getenv('CHROMIUM_PATH','/usr/bin/chromium'),headless=True,args=['--no-sandbox'])
 page=b.new_page(viewport={'width':1440,'height':900},accept_downloads=True)
 errors=[]; page.on('pageerror',lambda err:errors.append(str(err)))
 mock='''
 window.rev=0;window.calls=[];window.mockRole='guest';window.state=null;
 window.fetch=async(url,o={})=>{
  if(!String(url).startsWith('https://mcms-test.supabase.co'))return window.realFetch(url,o);
  let a=JSON.parse(o.body||'{}'),r=(o.headers?.Authorization||'').replace('Bearer ','')||'guest';
  const resp=(d,status=200)=>new Response(JSON.stringify(d),{status,headers:{'Content-Type':'application/json'}});
  if(!window.state){window.state=initial();window.state.members=window.state.members.slice(0,3);window.state.members[0].departments=['d0'];window.state.members[1].departments=['d0'];}
  let projection=()=>{let d=structuredClone(state);if(r==='guest'){for(let k of ['members','applications','equipment','loans','maintenance','registrations','tasks','finance','audit'])d[k]=[];d.settings.openingCash=0;d.settings.openingBank=0;}if(r!=='admin'){d.finance=[];d.audit=[];d.settings.openingCash=0;d.settings.openingBank=0;}if(['member','manager'].includes(r)){let ids=r==='member'?['m0']:['m0','m1'];d.members=d.members.filter(x=>ids.includes(x.id));for(let k of ['loans','registrations','tasks','awards'])d[k]=d[k].filter(x=>ids.includes(x.member));d.applications=[];d.maintenance=[];d.products=d.products.filter(x=>(x.contributors||[]).some(i=>ids.includes(i)));}return {role:r,revision:rev,data:d,member_id:r==='guest'?null:'m0',department_id:r==='manager'?'d0':null};};
  calls.push({url,a,r});
  if(url.includes('/auth/v1/token'))return resp({access_token:a.email?.split('@')[0]||r,refresh_token:'fake',expires_at:9999999999});
  if(url.includes('/auth/v1/logout'))return resp({});
  if(url.endsWith('/mcms_read'))return resp(projection());
  if(url.endsWith('/mcms_v3_issue_qr'))return resp({token:'12345678-1234-1234-1234-123456789abc',expires_at:new Date(Date.now()+600000).toISOString()});
  if(url.endsWith('/mcms_v3_self')){let k=a.p_kind==='loan'?'loans':'registrations';state[k].unshift({id:'new'+(++rev),code:'NEW',member:'m0',equipment:a.p_target,activity:a.p_target,start:a.p_start,end:a.p_end,quantity:a.p_quantity,status:'Chờ duyệt'});return resp(projection());}
  if(url.endsWith('/mcms_v3_task')){state.tasks.unshift({id:'newtask',name:a.p_name,member:a.p_member,deadline:a.p_deadline,status:'Chưa thực hiện',progress:0});rev++;return resp(projection());}
  if(url.endsWith('/mcms_v3_redeem_qr')){rev++;return resp(projection());}
  if(url.endsWith('/mcms_v3_reports'))return resp([{kind:'month',period_start:'2026-11-01',period_end:'2026-11-30',generated_at:'2026-12-01',source_revision:1,summary:{'Hoạt động trong kỳ':3}}]);
  return resp({message:'Unexpected URL'},400);
 };'''.replace(' window.rev=0;', ' window.realFetch=window.fetch.bind(window);window.rev=0;Object.defineProperty(window,"sessionStorage",{value:{getItem(){return null},setItem(){},removeItem(){}}});')
 html=(root/'dist/index.html').read_text().replace('<script src="/qr.js"></script>','<script>'+(root/'public/qr.js').read_text()+'</script>').replace('<head>','<head><script>'+mock+'</script>',1);page.set_content(html,wait_until='load');page.get_by_role('button',name='Đăng nhập',exact=True).wait_for()
 def login(r):
  page.get_by_role('button',name='Đăng nhập',exact=True).click();page.locator('[name=email]').fill(r+'@example.com');page.locator('[name=password]').fill('dummy-password');page.get_by_role('button',name='Đăng nhập',exact=True).click();page.get_by_role('heading',name='Xin chào,',exact=False).wait_for()
 def logout():
  page.get_by_role('button',name='Đăng xuất').click();page.get_by_role('button',name='Đăng nhập',exact=True).wait_for()
 login('admin');page.get_by_role('button',name='Lịch hoạt động',exact=True).click();page.get_by_role('button',name='QR điểm danh').first.click();page.get_by_role('img',name='Mã QR MCMS').wait_for();assert page.locator('[aria-label="Liên kết QR"]').input_value().endswith('123456789abc');print('PASS QR generator and issue RPC')
 # Export a QR SVG for an independent decode test.
 with page.expect_download() as dl:page.get_by_role('button',name='Tải QR SVG').click()
 dl.value.save_as('/tmp/mcms-v3-qr.svg')
 page.evaluate('closeModal()');page.get_by_role('button',name='Báo cáo định kỳ',exact=True).click();page.get_by_text('Tháng · 01/11/2026',exact=False).wait_for();
 with page.expect_download() as dl:page.get_by_role('button',name='Excel',exact=True).click()
 assert dl.value.suggested_filename.endswith('.xlsx');print('PASS report archive export')
 page.get_by_role('button',name='Báo cáo',exact=True).click();page.locator('#period-month').fill('2026-11');page.get_by_role('button',name='Quý',exact=True).click();assert page.evaluate('reportFrom')=='2026-10-01';assert page.evaluate('reportTo')=='2026-12-31';print('PASS quarter period')
 page.get_by_role('button',name='Cài đặt',exact=True).click();page.locator('#role-email').fill('manager@example.com');page.locator('#role-kind').select_option('manager');page.locator('#role-member').select_option('m0');page.locator('#role-dept').select_option('d0');page.get_by_role('button',name='Tạo SQL').click();assert "'manager','m0','d0'" in page.locator('#role-sql').input_value();print('PASS scoped role SQL generator')
 logout();login('manager');assert page.locator('.nav').filter(has_text='Kinh phí').count()==0;page.get_by_role('button',name='Nhiệm vụ',exact=True).click();page.get_by_role('button',name='Giao nhiệm vụ').click();page.locator('[name=name]').fill('Nhiệm vụ trong ban');page.locator('[name=member]').select_option('m1');page.get_by_role('button',name='Lưu',exact=True).click();page.get_by_text('Đã cập nhật nhiệm vụ.').wait_for();assert page.evaluate("calls.some(c=>c.url.endsWith('mcms_v3_task')&&c.a.p_member==='m1')");print('PASS manager scoped task UI')
 logout();login('member');assert page.locator('.nav').filter(has_text='Kinh phí').count()==0;assert page.evaluate('rows("members").length')==1;page.get_by_role('button',name='Trang thiết bị',exact=True).click();page.get_by_role('button',name='Đăng ký mượn',exact=True).first.click();page.get_by_role('button',name='Gửi yêu cầu').click();page.get_by_text('Đã gửi yêu cầu mượn.').wait_for();print('PASS member loan request UI')
 page.get_by_role('button',name='Quét mã QR',exact=True).click();page.locator('[name=qr]').fill('12345678-1234-1234-1234-123456789abc');page.get_by_role('button',name='Xác nhận QR').click();page.get_by_text('Đã xác nhận QR thành công.').wait_for();assert page.evaluate("calls.some(c=>c.url.endsWith('mcms_v3_redeem_qr')&&c.a.p_token==='12345678-1234-1234-1234-123456789abc')");print('PASS QR redeem UI')
 page.set_viewport_size({'width':390,'height':844});page.get_by_role('button',name='Menu',exact=True).click();page.get_by_role('button',name='Tổng quan',exact=True).click();assert page.evaluate('document.documentElement.scrollWidth <= innerWidth+2');page.screenshot(path='/tmp/mcms-v3-mobile.png');print('PASS member 390px')
 assert not errors, errors;print('PASS no browser JS exceptions');b.close()
