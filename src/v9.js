/* v9: adaptive lightweight polling, diagnostics and reconnect controls. */
let v9ChatAt=0,v9ChatErrors=0,v9WorkAt=0,v9WorkErrors=0;
function v9ChatSuccess(){v9ChatErrors=0;v9ChatAt=Date.now()+2000}
function v9ChatFailure(){v9ChatAt=Date.now()+v9Delay(++v9ChatErrors)}
function v9WorkspaceSuccess(){v9WorkErrors=0;v9WorkAt=Date.now()+6000}
function v9WorkspaceFailure(){v9WorkAt=Date.now()+v9Delay(++v9WorkErrors)}
function v9Tick(){
 if(!internal()||!session||document.hidden||!navigator.onLine||busy)return;
 if(page==='chat'&&Date.now()>=v9ChatAt&&!v6ChatBusy){v9ChatAt=Date.now()+2000;v6ChatLoad()}
 if(Date.now()>=v9WorkAt&&!v7WorkBusy){v9WorkAt=Date.now()+6000;v7LoadWorkspace()}
}
setInterval(v9Tick,1000);
function v9Resume(){v9ChatAt=v9WorkAt=0;v9Tick()}
window.addEventListener('online',()=>{v9Resume();if(session&&!internal()&&!busy&&!v5PendingFactor&&document.querySelector('.cloud-login')&&!document.querySelector('form[onsubmit=\"login(event)\"]'))startCloud()});
document.addEventListener('visibilitychange',()=>{if(!document.hidden)v9Resume()});
const v9RenderBase=render;render=function(){
 v9RenderBase();
 if(internal()){
  document.querySelector('.top .left')?.insertAdjacentHTML('beforeend','<button class="chip v9-sync" id="v9-sync-status" onclick="v9Details()" aria-label="Chi tiết đồng bộ" title="Bấm để kiểm tra kết nối">Đồng bộ</button>');
  v9Status();
 }
};
function v9Details(){
 const last=v9LastOK?new Date(v9LastOK).toLocaleString('vi-VN'):'Chưa có';
 const age=v6Meta?Math.max(0,Math.ceil((V6_TTL-(Date.now()-v6Meta.start))/60000)):0;
 openModal('<h2>Trạng thái kết nối</h2><div class="listrow"><b>Internet</b><span>'+(navigator.onLine?'Đang kết nối':'Ngoại tuyến')+'</span></div><div class="listrow"><b>Cơ chế đồng bộ</b><span>'+(live?'Realtime + dự phòng':'Kiểm tra định kỳ')+'</span></div><div class="listrow"><b>Đồng bộ gần nhất</b><span>'+esc(last)+'</span></div><div class="listrow"><b>Độ trễ lần kiểm tra gần nhất</b><span>'+ (v9Rtt?v9Rtt+' ms':'—')+'</span></div><div class="listrow"><b>Phiên còn tối đa</b><span>'+age+' phút</span></div><div class="listrow"><b>RPC tối ưu v9</b><span>'+(v9Probe?'Đang bật':'Chưa cài SQL 16 / tải dự phòng')+'</span></div><p class="small muted">Mất mạng không tự đăng xuất. Dữ liệu đang hiển thị có thể chưa mới nhất. Các thao tác ghi chỉ thành công khi máy chủ xác nhận; không tự gửi lại giao dịch.</p><button class="btn primary" onclick="closeModal();v9Retry()">Đồng bộ ngay</button>')
}
function v9Retry(){v9Probe=true;v9Next=0;v9Resume();refreshCloud()}
document.head.insertAdjacentHTML('beforeend','<style>.v9-sync{cursor:pointer;border:1px solid #9ccbb0;color:#14764b;background:#eaf8ef;font-size:11px;white-space:normal;text-align:left;max-width:210px}.v9-sync[data-state=warn]{color:#9a5300;background:#fff3da;border-color:#f0c981}.dark .v9-sync{background:#153c32;color:#a7f3ce}.dark .v9-sync[data-state=warn]{background:#563c1f;color:#ffd18b}@media(max-width:700px){.v9-sync{max-width:140px;font-size:10px}}</style>');
