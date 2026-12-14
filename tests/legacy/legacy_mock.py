# Run with Python + Playwright + Chromium. Mock only; does not test real PostgreSQL.
import json, pathlib, copy, re, os
from playwright.sync_api import sync_playwright
root=pathlib.Path(__file__).resolve().parents[1]
html=(root/'dist/index.html').read_text()
assert 'sb_publishable_test' in html, 'Build first with mock env variables.'
state={'version':1,'seq':{},'settings':{'title':'CLB Truyền thông Đoàn phường Mỹ Ngãi','intro':'Giới thiệu thử nghiệm','contact':'','social':'','openingCash':0,'openingBank':0,'attendancePoints':5,'taskPoints':10,'productPoints':10,'dark':False}}
for k in ['departments','members','applications','equipment','loans','maintenance','activities','registrations','tasks','products','finance','awards','announcements','audit']:state[k]=[]
rev=0; conflict=False; calls=[]; errors=[]
with sync_playwright() as p:
 b=p.chromium.launch(executable_path=os.getenv('CHROMIUM_PATH','/usr/bin/chromium'),headless=True,args=['--no-sandbox'])
 page=b.new_page(viewport={'width':1440,'height':900},accept_downloads=True)
 page.on('pageerror',lambda err: errors.append(str(err)))
 mock_js="""<script>
 let state=STATE, rev=0, conflict=false;
 Object.defineProperty(window,'sessionStorage',{value:{getItem(){return null},setItem(){},removeItem(){}}});
 window.fetch=async(url,opts={})=>{
  let p=JSON.parse(opts.body||'{}'), role=(opts.headers?.Authorization||'').replace('Bearer ','')||'guest';
  let response=(data,status=200)=>new Response(JSON.stringify(data),{status,headers:{'Content-Type':'application/json'}});
  const projection=()=>{let d=structuredClone(state);if(role==='guest'){for(let k of ['members','applications','equipment','loans','maintenance','registrations','tasks','finance','audit'])d[k]=[];d.settings.openingCash=0;d.settings.openingBank=0;}if(role==='leader'){d.finance=[];d.audit=[];d.settings.openingCash=0;d.settings.openingBank=0;}return {role,revision:rev,data:d}};
  if(url.includes('/auth/v1/token'))return response({access_token:p.email==='leader@example.com'?'leader':'admin',refresh_token:'fake',expires_at:9999999999});
  if(url.includes('/auth/v1/logout'))return response({});
  if(url.endsWith('/mcms_read'))return response(projection());
  if(url.endsWith('/mcms_write')){if(conflict)return response({code:'40001',message:'MCMS_CONFLICT'},409);if(p.p_revision!==rev||!['admin','leader'].includes(role))return response({message:'Denied'},403);state=p.p_data;rev++;return response(projection());}
  if(url.endsWith('/mcms_public_submit'))return role==='guest'&&p.p_kind==='applications'&&p.p_payload.name==='Người thử nghiệm'?response({ok:true}):response({message:'Wrong form'},400);
  return response({message:'Unexpected URL'},400);
 };
 </script>""".replace('STATE',json.dumps(state,ensure_ascii=False))
 page.set_content(html.replace('<head>','<head>'+mock_js,1),wait_until='load');page.get_by_role('heading',name='CLB Truyền thông Đoàn phường Mỹ Ngãi').wait_for();assert page.get_by_role('button',name='Đăng nhập').count()==1
 assert page.locator('.nav').filter(has_text='Nhân sự').count()==0
 page.get_by_role('button',name='Đăng ký thành viên').click();page.locator('[name=name]').fill('Người thử nghiệm');page.locator('[name=phone]').fill('0912345678');page.get_by_role('button',name='Lưu dữ liệu').click();page.get_by_text('Đã gửi hồ sơ.',exact=False).wait_for();print('PASS public registration')
 def sign_in(email):
  page.get_by_role('button',name='Đăng nhập',exact=True).click();page.locator('[name=email]').fill(email);page.locator('[name=password]').fill('dummy-password');page.get_by_role('button',name='Đăng nhập',exact=True).click();page.get_by_role('heading',name=re.compile('Xin chào')).wait_for()
 sign_in('admin@example.com');print('PASS Auth UI + admin')
 page.locator('.nav').filter(has_text='Nhân sự').click();page.get_by_role('button',name='Thêm mới').click();page.locator('[name=name]').fill('Thành viên kiểm thử');page.get_by_role('button',name='Lưu dữ liệu').click();page.get_by_text('Đã lưu dữ liệu · Đã đồng bộ').wait_for();assert page.evaluate('state.members.length')==1;print('PASS member save RPC')
 page.evaluate("conflict=true");page.get_by_role('button',name='Thêm mới').click();page.locator('[name=name]').fill('Không được ghi đè');page.get_by_role('button',name='Lưu dữ liệu').click();page.get_by_text('Dữ liệu đã thay đổi ở thiết bị khác.',exact=False).wait_for();assert page.get_by_text('Không được ghi đè').count()==0;assert page.evaluate('state.members.length')==1;page.evaluate("conflict=false");print('PASS conflict rollback')
 for i in range(page.locator('.nav').count()):page.locator('.nav').nth(i).click();page.wait_for_timeout(40)
 page.get_by_role('button',name='Báo cáo',exact=True).click();
 with page.expect_download() as dl:page.get_by_role('button',name='Excel XLSX').click()
 assert dl.value.suggested_filename.endswith('.xlsx');print('PASS module rendering and Excel download')
 page.locator('.nav').filter(has_text='Tổng quan').click();page.set_viewport_size({'width':390,'height':844});page.wait_for_timeout(200);assert page.evaluate('document.documentElement.scrollWidth <= innerWidth+2');print('PASS 390px viewport')
 page.set_viewport_size({'width':1440,'height':900});page.get_by_role('button',name='Đăng xuất').click();page.get_by_role('button',name='Đăng nhập',exact=True).wait_for();sign_in('leader@example.com');assert page.locator('.nav').filter(has_text='Kinh phí').count()==0;assert page.locator('.nav').filter(has_text='Sao lưu').count()==0;print('PASS leader view')
 assert not errors,errors
 print('PASS no browser JS exceptions');b.close()
