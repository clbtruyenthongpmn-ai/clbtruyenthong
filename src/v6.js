/* v6: session continuity, internal messaging, camera QR. */
const V6_TTL=18*3600000, V6_KEY='mcms-v6-session:'+CONFIG.url;
let v6Meta=null,v6ExpiryBusy=false,v6ChatPeer='',v6Directory=[],v6ChatRows=[],v6ChatBusy=false,v6ChatError='',v6ChatGen=0,v6Camera=null,v6CameraRun=0,v6ChatDraftId=null;
function v6Transient(e){return !navigator.onLine||e instanceof TypeError||['TimeoutError','AbortError'].includes(e?.name)||e?.status===429||e?.status>=500||/Failed to fetch|NetworkError|Load failed/i.test(e?.message||'')}
function v6Read(){try{return JSON.parse(localStorage.getItem(V6_KEY)||'null')}catch{return null}}
function v6Sid(s){try{return JSON.parse(atob(s.access_token.split('.')[1].replace(/-/g,'+').replace(/_/g,'/'))).session_id||s.user?.id}catch{return s?.user?.id||s?.access_token}}
function v6Valid(x,now=Date.now()){return !!(x?.session?.access_token&&x?.session?.refresh_token&&Number.isFinite(x.start)&&Number.isFinite(x.last)&&now-x.start<V6_TTL&&now-x.last<V6_TTL&&x.start<=now+60000&&x.last<=now+60000)}
function v6Save(){try{if(v6Meta)localStorage.setItem(V6_KEY,JSON.stringify(v6Meta));else localStorage.removeItem(V6_KEY)}catch{}}
function v6RestoreSession(){const x=v6Read();if(v6Valid(x)){v6Meta=x;return x.session}v6Meta=null;v6Save();return null}
const v6RememberBase=remember;remember=function(s){if(s){const now=Date.now(),stored=v6Read(),old=v6Meta||stored;const same=old&&v6Sid(old.session)===v6Sid(s);v6Meta={session:s,start:same?old.start:now,last:same?Math.max(old.last,stored?.last||0):now};v6Save()}else{v6Meta=null;v6Save();v6ChatGen++;v6ChatRows=[];v6Directory=[];v6ChatPeer='';v6ChatDraftId=null;v6ChatError='';v6StopCamera()}return v6RememberBase(s)};
function v6Activity(){if(!session||!v6Meta||document.hidden)return;const now=Date.now();if(!v6Valid(v6Meta,now)){v6Expire();return}if(now-v6Meta.last<15000)return;const stored=v6Read();if(stored&&v6Sid(stored.session)===v6Sid(session))v6Meta={...stored,last:now};else v6Meta.last=now;v6Save()}
for(const ev of ['pointerdown','keydown','touchstart','scroll'])window.addEventListener(ev,v6Activity,{passive:true});
async function v6Expire(){if(v6ExpiryBusy||!session)return;v6ExpiryBusy=true;const old=session;remember(null);db=blank();lastState=null;role='guest';myMember=myDepartment=null;closeModal();screen('Phiên đã hết 18 giờ. Vui lòng đăng nhập lại.',true);try{await request('/auth/v1/logout?scope=local',{},old.access_token)}catch{}finally{v6ExpiryBusy=false}}
// Fast path does not contend on a cross-tab lock. Only one refresh may be in flight.
let v9RefreshPromise=null,v9RefreshOwner=null;
const v9Expiry=s=>Number(s?.expires_at)||0;
function v9AdoptSaved(owner){
 const saved=v6Read();
 if(v6Valid(saved)&&v6Sid(saved.session)===owner){v6Meta=saved;session=saved.session}
}
function v9AuthEnd(message){
 remember(null);v5PendingFactor=null;db=blank();lastState=null;role='guest';myMember=myDepartment=null;closeModal();screen(message,true);
}
token=async function(force=false,rejected=null){
 if(!session)return null;
 if(!v6Valid(v6Meta)){await v6Expire();throw Object.assign(Error('Phiên đã hết 18 giờ'),{status:401})}
 const owner=v6Sid(session),gen=connectionGeneration;
 v9AdoptSaved(owner);
 const usable=()=>v9Expiry(session)>Date.now()/1000+60;
 if((!force&&usable())||(force&&rejected&&session.access_token!==rejected&&usable()))return session.access_token;
 if(v9RefreshPromise&&v9RefreshOwner===owner)return v9RefreshPromise;
 const work=async()=>{
  if(!session||v6Sid(session)!==owner||gen!==connectionGeneration||!v6Valid(v6Meta))throw Object.assign(Error('Phiên đã thay đổi.'),{code:'MCMS_STALE'});
  v9AdoptSaved(owner);
  if((!force&&usable())||(force&&rejected&&session.access_token!==rejected&&usable()))return session.access_token;
  const refresh=session.refresh_token;
  try{
   const next=await request('/auth/v1/token?grant_type=refresh_token',{refresh_token:refresh});
   if(!session||v6Sid(session)!==owner||gen!==connectionGeneration||!v6Valid(v6Meta))throw Object.assign(Error('Phiên đã thay đổi.'),{code:'MCMS_STALE'});
   if(!next.access_token||!next.refresh_token)throw Error('Phản hồi làm mới phiên không hợp lệ.');
   remember({...next,user:next.user||session.user,expires_at:next.expires_at||Math.floor(Date.now()/1000)+Number(next.expires_in||3600)});
   return session.access_token;
  }catch(e){
   if(!session||gen!==connectionGeneration||v6Sid(session)!==owner)throw e;
   // Another tab may already have rotated the token. Prefer that session.
   v9AdoptSaved(owner);if(session.refresh_token!==refresh&&usable())return session.access_token;
   // Only a definitive revocation/absent session ends login. Reuse races and network errors retry later.
   if(['session_not_found','user_banned','refresh_token_not_found','refresh_token_already_used'].includes(e.code)){
    await new Promise(r=>setTimeout(r,700));
    if(!session||gen!==connectionGeneration||v6Sid(session)!==owner)throw e;
    v9AdoptSaved(owner);if(session.refresh_token!==refresh&&usable())return session.access_token;
    if(['session_not_found','user_banned','refresh_token_not_found'].includes(e.code))v9AuthEnd('Phiên không còn hiệu lực. Vui lòng đăng nhập lại.');
   }
   throw e;
  }
 };
 const promise=navigator.locks?navigator.locks.request(V6_KEY,work):work();
 v9RefreshPromise=promise;v9RefreshOwner=owner;
 try{return await promise}finally{if(v9RefreshPromise===promise){v9RefreshPromise=null;v9RefreshOwner=null}}
};
window.addEventListener('storage',e=>{if(e.key!==V6_KEY||!session)return;const x=v6Read();if(!v6Valid(x)||v6Sid(x.session)!==v6Sid(session)){v6Meta=null;v6RememberBase(null);v6ChatGen++;v6ChatRows=[];v6Directory=[];v6StopCamera();db=blank();lastState=null;role='guest';closeModal();screen('Phiên đã thay đổi ở cửa sổ khác. Mở lại để tiếp tục.',false)}else{v6Meta=x;session=x.session}});
function v6Tick(){if(session&&!v6Valid(v6Meta))v6Expire();}
setInterval(v6Tick,5000);document.addEventListener('visibilitychange',()=>{if(document.hidden)v6StopCamera();else v6Tick()});
window.addEventListener('pagehide',v6StopCamera);
pages.push(['chat','Trao đổi công việc','users']);
const v6PageBase=renderPage;renderPage=function(){return page==='chat'?v6ChatPage():v6PageBase()};
const v6NavBase=vipNav;vipNav=function(){return v6NavBase()+(internal()?`<button class="nav ${page==='chat'?'active':''}" ${action('go','chat')}>${ic('users')}<span>Trao đổi công việc</span></button>`:'')};
const v6RenderBase=render;render=function(){if(page!=='qr')v6StopCamera();let draft=page==='chat'?document.getElementById('v6-message')?.value:'';v6RenderBase();const foot=document.querySelector('.navfoot');if(foot)foot.innerHTML='VIP PRO · v11.0.1<br>Đoàn phường Mỹ Ngãi';if(page==='chat'){const el=document.getElementById('v6-message');if(el&&draft)el.value=draft;queueMicrotask(()=>v6ChatLoad(true))}};
function v6ChatPage(){return heading('Trao đổi công việc','Chat chung CLB và tin nhắn riêng · chỉ tài khoản nội bộ')+`<div class="card"><label>Cuộc trò chuyện<select id="v6-peer" onchange="v6SelectPeer(this.value)"><option value="">Nhóm chung CLB</option>${v6Directory.map(x=>`<option value="${esc(x.id)}" ${x.id===v6ChatPeer?'selected':''}>${esc(x.name)}</option>`).join('')}</select></label><div class="actions">${btn('Tải lại',action('v6ChatLoad',true))}${btn('Tin cũ hơn',action('v6ChatOlder'))}</div><div id="v6-messages" role="log" aria-live="polite" style="height:clamp(220px,48vh,540px);overflow:auto;border:1px solid var(--line);border-radius:12px;padding:12px"></div><p id="v6-chat-error" role="status" class="small muted"></p><form onsubmit="v6ChatSend(event)"><label>Tin nhắn<textarea id="v6-message" maxlength="2000" required rows="3" placeholder="Nhập nội dung trao đổi..."></textarea></label><button type="submit" class="btn primary">Gửi tin nhắn</button></form></div>`}
function v6PaintChat(force=false){const el=document.getElementById('v6-messages');if(!el)return;const near=el.scrollHeight-el.scrollTop-el.clientHeight<70;el.innerHTML=v6ChatRows.map(m=>`<div style="margin:8px 0;display:flex;justify-content:${m.sender===v5UserId()?'flex-end':'flex-start'}"><div style="max-width:86%;padding:10px 14px;border-radius:14px;border:1px solid #93b9d5"><b class="small">${esc(m.sender_name)}</b><div style="white-space:pre-wrap;overflow-wrap:anywhere">${esc(m.body)}</div><small class="muted">${esc(new Date(m.created_at).toLocaleString('vi-VN'))}</small></div></div>`).join('')||empty('Chưa có tin nhắn.');if(force||near)el.scrollTop=el.scrollHeight;const err=document.getElementById('v6-chat-error');if(err)err.textContent=v6ChatError}
async function v6ChatLoad(force=false){if(!internal()||page!=='chat'||v6ChatBusy)return;v6ChatBusy=true;const g=v6ChatGen,peer=v6ChatPeer;try{if(force||!v6Directory.length){const list=await rpc('mcms_v6_chat_directory');if(g!==v6ChatGen||!internal())return;v6Directory=list;const el=document.getElementById('v6-peer');if(el){el.innerHTML='<option value="">Nhóm chung CLB</option>'+list.map(x=>`<option value="${esc(x.id)}">${esc(x.name)}</option>`).join('');el.value=peer}}const data=await rpc('mcms_v6_chat_read',{p_peer:peer||null});if(g!==v6ChatGen||page!=='chat'||!internal())return;const map=new Map(v6ChatRows.map(x=>[x.id,x]));for(const x of data)map.set(x.id,x);v6ChatRows=[...map.values()].sort((a,b)=>a.id-b.id);v6ChatError='';v6PaintChat(force)}catch(e){if(g===v6ChatGen){v6ChatError=e.message;v6PaintChat()}}finally{v6ChatBusy=false}}
function v6SelectPeer(peer){const draft=document.getElementById('v6-message');if(draft?.value.trim()&&!confirm('Bỏ tin nhắn chưa gửi để chuyển cuộc trò chuyện?')){document.getElementById('v6-peer').value=v6ChatPeer;return}if(draft)draft.value='';v6ChatGen++;v6ChatPeer=peer;v6ChatRows=[];v6ChatDraftId=null;v6PaintChat(true);v6ChatLoad(true)}
async function v6ChatOlder(){if(!v6ChatRows.length)return;const g=v6ChatGen;try{const data=await rpc('mcms_v6_chat_read',{p_peer:v6ChatPeer||null,p_before:v6ChatRows[0].id});if(g!==v6ChatGen)return;v6ChatRows=[...data,...v6ChatRows];v6PaintChat()}catch(e){toast(e.message)}}
async function v6ChatSend(e){e.preventDefault();const el=document.getElementById('v6-message'),body=el.value.trim(),peer=v6ChatPeer,g=v6ChatGen,b=e.target.querySelector('button');if(!body||body.length>2000||b.disabled)return;b.disabled=true;const old=v6ChatDraftId;const id=old&&old.body===body&&old.peer===peer?old.id:crypto.randomUUID();v6ChatDraftId={body,peer,id};try{await rpc('mcms_v6_chat_send',{p_peer:peer||null,p_body:body,p_client_id:id});if(g===v6ChatGen){v6ChatDraftId=null;if(el.value.trim()===body)el.value='';await v6ChatLoad(true)}}catch(e){toast('Chưa xác nhận gửi: '+e.message)}finally{b.disabled=false}}
const v6QrBase=qrPage;qrPage=function(){return v6QrBase()+`<div class="card" style="margin-top:16px"><h2>Máy quét QR bằng camera</h2><p>Cho phép camera, đưa mã vào khung hình. Mã được điền vào ô xác nhận; không tự điểm danh khi chưa nhấn xác nhận.</p><div class="actions">${btn('Mở camera',action('v6StartCamera'),'primary')}${btn('Dừng camera',action('v6StopCamera'))}</div><video id="v6-camera" autoplay muted playsinline style="width:100%;max-height:340px;background:#102438;border-radius:12px" hidden></video><p id="v6-camera-status" role="status" class="small muted"></p></div>`};
function v6StopCamera(){v6CameraRun++;if(v6Camera){v6Camera.getTracks().forEach(t=>t.stop());v6Camera=null}const v=document.getElementById('v6-camera');if(v){v.srcObject=null;v.hidden=true}}
async function v6Decoder(){if('BarcodeDetector'in window){try{const formats=await BarcodeDetector.getSupportedFormats();if(formats.includes('qr_code'))return new BarcodeDetector({formats:['qr_code']})}catch{}}if(!window.jsQR)await new Promise((resolve,reject)=>{const s=document.createElement('script');s.src='/jsQR.js';s.onload=resolve;s.onerror=reject;document.head.append(s)});if(!window.jsQR)throw Error('Thiếu thư viện quét QR');const c=document.createElement('canvas'),ctx=c.getContext('2d',{willReadFrequently:true});return {detect(v){c.width=Math.min(v.videoWidth,800);c.height=Math.round(v.videoHeight*c.width/v.videoWidth);ctx.drawImage(v,0,0,c.width,c.height);const d=ctx.getImageData(0,0,c.width,c.height),q=window.jsQR(d.data,d.width,d.height);return q?[{rawValue:q.data}]:[]}}}
async function v6StartCamera(){v6StopCamera();const run=v6CameraRun,video=document.getElementById('v6-camera'),status=document.getElementById('v6-camera-status');if(!video||!internal())return;try{if(!navigator.mediaDevices?.getUserMedia)throw Error('Camera cần HTTPS và trình duyệt hỗ trợ');const decoder=await v6Decoder();if(run!==v6CameraRun)return;const stream=await navigator.mediaDevices.getUserMedia({video:{facingMode:{ideal:'environment'}},audio:false});if(run!==v6CameraRun||!video.isConnected){stream.getTracks().forEach(t=>t.stop());return}v6Camera=stream;video.hidden=false;video.srcObject=stream;await video.play();status.textContent='Đang quét mã QR…';const scan=async()=>{if(run!==v6CameraRun||!video.isConnected){if(run===v6CameraRun)v6StopCamera();return}try{if(video.readyState>=2){const results=await decoder.detect(video);if(run!==v6CameraRun)return;for(const q of results){let t=q.rawValue;if(!validQR(t)){try{const u=new URL(t);t=u.origin===location.origin?new URLSearchParams(u.hash.slice(1)).get('qr'):''}catch{t=''}}if(validQR(t)){const input=document.querySelector('input[name="qr"]');if(input)input.value=t;v6StopCamera();status.textContent='Đã nhận mã. Kiểm tra và nhấn Xác nhận QR.';return}}}}catch{}setTimeout(scan,180)};scan()}catch(e){v6StopCamera();status.textContent='Không mở được máy quét: '+(e.message||e.name)+'. Dùng camera mặc định hoặc dán mã QR.'}}
