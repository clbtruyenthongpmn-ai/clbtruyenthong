/* v10: public scheduling, simple registration, leader-approved attendance. */
function v10EndValue(start,end,manual){
 if(manual||!start||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(start))return end;
 return start.slice(0,10)+'T'+(end?.slice(11,16)||start.slice(11,16));
}
function v10IsOpen(a,now=v7Now()){return !!a&&a.public==='Có'&&['Sắp diễn ra','Đang thực hiện'].includes(a.status)&&typeof a.end==='string'&&(a.end.length===10?a.end>=now.slice(0,10):a.end.replace(' ','T')>now)}
function v10RegState(id){return myMember?rows('registrations').find(r=>r.activity===id&&r.member===myMember&&r.status!=='Từ chối'):null}
function v10RegButton(a){
 if(!a)return '';
 const own=v10RegState(a.id);
 if(own&&own.status!=='Chờ duyệt')return tag(own.status==='Đã điểm danh'?'Đã điểm danh':'Đã đăng ký');
 if(!v10IsOpen(a))return '';
 if(registered(a.id)>=num(a.capacity)&&!own)return tag('Đã đủ số lượng');
 if(internal()&&!myMember)return staff()?btn('Thêm người tham gia',action('v10AddParticipant',a.id)):'';
 return btn(own?'Xác nhận tham gia':'Đăng ký tham gia',action('registerActivity',a.id),'primary');
}
const v10OldRegister=registerActivity;
registerActivity=function(id){
 const a=by('activities',id);if(!v10IsOpen(a))return toast('Lịch không còn mở đăng ký.');
 if(!internal())return v10OldRegister(id);
 if(!myMember){if(staff())return v10AddParticipant(id);return toast('Tài khoản chưa liên kết hồ sơ thành viên.');}
 const own=v10RegState(id);if(own&&own.status!=='Chờ duyệt')return toast('Bạn đã đăng ký tham gia.');
 if(registered(id)>=num(a.capacity)&&!own)return toast('Hoạt động đã đủ số lượng.');
 if(busy)return;
 return v3Mutation('mcms_v10_register',{p_activity:id},'Đã xác nhận tham gia.');
};
selfRegister=registerActivity;
function v10AddParticipant(id){if(!staff()||!v10IsOpen(by('activities',id)))return;edit('registrations','',{activity:id,status:'Đã xác nhận'})}
function v10CanApprove(r){const a=by('activities',r?.activity);return leader()&&['Chờ duyệt','Đã xác nhận'].includes(r?.status)&&a&&a.status!=='Đã hủy'&&String(a.start).replace(' ','T')<=v7Now()}
attendance=function(id){const r=by('registrations',id);if(!v10CanApprove(r))return toast('Chỉ Ban Chủ nhiệm duyệt điểm danh khi hoạt động đã bắt đầu.');if(!confirm('Xác nhận đã tham gia: '+(label('members',r.member)!=='—'?label('members',r.member):r.guestName||r.code)+'?'))return;return v3Mutation('mcms_v10_attendance',{p_id:id},'Đã duyệt điểm danh.');};
const v10ActionsBase=rowActions;
rowActions=function(k,r){
 if(k==='activities'){
  let a=btn('Xem',action('detail',k,r.id));if(staff())a+=btn('Sửa',action('edit',k,r.id))+btn('Xóa',action('remove',k,r.id),'danger');
  return '<div class="rowbuttons">'+a+v10RegButton(r)+(staff()&&myMember&&v10IsOpen(r)?btn('Thêm người',action('v10AddParticipant',r.id)):'')+'</div>';
 }
 if(k==='registrations'){
  let a=btn('Xem',action('detail',k,r.id));
  if(v10CanApprove(r))a+=btn('Duyệt điểm danh',action('attendance',r.id),'primary');
  if(staff()&&r.status!=='Đã điểm danh')a+=btn('Sửa',action('edit',k,r.id))+btn('Xóa',action('remove',k,r.id),'danger');
  return '<div class="rowbuttons">'+a+'</div>';
 }
 return v10ActionsBase(k,r);
};
const v10DetailBase=detail;
detail=function(k,id){
 v10DetailBase(k,id);
 if(!document.getElementById('modal').classList.contains('open'))return;
 const dialog=document.getElementById('dialog');
 if(k==='activities'){
  dialog.querySelectorAll('button').forEach(b=>{if(b.textContent.trim()==='Đăng ký tham gia')b.remove()});
  dialog.insertAdjacentHTML('beforeend','<div class="actions">'+v10RegButton(by(k,id))+(staff()&&myMember&&v10IsOpen(by(k,id))?btn('Thêm người tham gia',action('v10AddParticipant',id)):'')+'</div>');
 }
 if(k==='registrations'&&v10CanApprove(by(k,id)))dialog.insertAdjacentHTML('beforeend',btn('Duyệt điểm danh',action('attendance',id),'primary'));
};
const v10ActivityLineBase=v7ActivityLine;
v7ActivityLine=function(a){return v10ActivityLineBase(a).replace(/<\/div>$/,v10RegButton(a)+'</div>')};
// All new/edited schedules and notices public, with no misleading privacy selector.
for(const k of ['activities','announcements']){
 SC[k].fields=SC[k].fields.filter(f=>f.k!=='public');
 SC[k].cols=SC[k].cols.filter(f=>f!=='public');
}
const v10EditBase=edit;
edit=function(k,id='',preset={}){
 if(k==='registrations'&&id&&by(k,id)?.status==='Đã điểm danh')return toast('Bản ghi đã điểm danh được giữ nguyên.');
 if(k==='activities'||k==='announcements')preset={...preset,public:'Có'};
 if(k==='registrations'&&!id&&internal())preset={status:'Đã xác nhận',...preset};
 const fields=SC[k]?.fields;
 if(k==='registrations')SC[k].fields=fields.map(f=>f.k==='status'?{...f,opts:f.opts.filter(s=>s!=='Đã điểm danh')}:f);
 try{v10EditBase(k,id,preset)}finally{if(k==='registrations')SC[k].fields=fields}
 const form=document.getElementById('edit-form');if(!form||modalPending?.k!==k)return;
 if(k==='activities'||k==='announcements')form.insertAdjacentHTML('afterbegin','<p class="notice">Nội dung sẽ được công khai, kể cả với khách chưa đăng nhập. Không nhập nội dung nội bộ hoặc dữ liệu cá nhân.</p>');
 if(k==='activities'&&!id){
  const start=form.elements.start,end=form.elements.end;if(!start||!end)return;
  let manual=false,autoDate=end.value.slice(0,10);
  if(start.value===end.value&&end.value.endsWith('T08:00'))end.value=end.value.slice(0,10)+'T09:00';
  const sync=()=>{end.value=v10EndValue(start.value,end.value,manual);autoDate=end.value.slice(0,10)};
  end.addEventListener('input',()=>{if(end.value.slice(0,10)!==autoDate)manual=true});
  end.addEventListener('change',()=>{if(end.value.slice(0,10)!==autoDate)manual=true});
  start.addEventListener('input',sync);start.addEventListener('change',sync);sync();
 }
};
const v10SubmitBase=submitEdit;
submitEdit=async function(e){if(modalPending&&['activities','announcements'].includes(modalPending.k))modalPending.r={...modalPending.r,public:'Có'};return v10SubmitBase(e)};
// Keep equipment QR only. Old attendance tokens are rejected by SQL.
const v10IssueBase=issueQR;
issueQR=function(kind,id){if(kind==='attendance')return toast('Điểm danh QR đã ngừng hỗ trợ.');return v10IssueBase(kind,id)};
qrPage=function(){return heading('QR thiết bị','Chỉ dùng để xác nhận nhận và trả thiết bị')+'<div class="card"><p>Việc điểm danh do Ban Chủ nhiệm duyệt ở mục Đăng ký / điểm danh.</p><form onsubmit="redeemQR(event)"><label>Liên kết hoặc mã QR thiết bị<input name="qr" required autocomplete="off" value="'+esc(pendingQR)+'"></label><label>Tình trạng thiết bị<input name="condition" maxlength="200"></label><button class="btn primary" type="submit">Xác nhận QR thiết bị</button></form><div class="actions">'+btn('Mở camera',action('v6StartCamera'))+btn('Dừng camera',action('v6StopCamera'))+'</div><video id="v6-camera" autoplay muted playsinline style="width:100%;max-height:360px" hidden></video><p id="v6-camera-status" class="small muted"></p></div>'};
for(const p of pages)if(p[0]==='qr')p[1]='QR thiết bị';
v7PersonalQR=function(){toast('Điểm danh QR đã ngừng hỗ trợ.')};
v7DeskStart=function(){toast('Điểm danh QR đã ngừng hỗ trợ.')};
v7DeskSubmit=async function(){return false};
// Refresh the public pages without replacing active forms or leaking private data.
let v10PublicBusy=false;
async function v10PublicSync(){
 if(session||internal()||busy||document.hidden||!navigator.onLine||editing()||v10PublicBusy||!document.getElementById('sidebar'))return;
 v10PublicBusy=true;const gen=connectionGeneration;
 try{const r=await rpc('mcms_read',{},true);if(gen!==connectionGeneration||session||internal()||busy||editing()||r.role!=='guest')return;if(r.revision!==revision){applyState(r);render()}}catch{}finally{v10PublicBusy=false}
}
setInterval(v10PublicSync,12000);window.addEventListener('online',v10PublicSync);

const v10DisplayBase=display;
display=function(k,r,c,plain=false){if(k==='announcements'&&c==='note'&&!plain)return '<div style="white-space:pre-wrap;overflow-wrap:anywhere;min-width:180px">'+esc(r.note||'')+'</div>';return v10DisplayBase(k,r,c,plain)};
