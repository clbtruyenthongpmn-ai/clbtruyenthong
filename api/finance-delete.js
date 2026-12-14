// Vercel Node function. Password is checked by Supabase Auth, never sent to SQL.
// This endpoint never logs or returns secrets/passwords. Secret stays on server.
export default async function handler(req,res){
  res.setHeader('Cache-Control','no-store'); res.setHeader('Content-Type','application/json; charset=utf-8');
  const reply=(status,message,code)=>res.status(status).json({message,code});
  if(req.method!=='POST'){res.setHeader('Allow','POST');return reply(405,'Chỉ hỗ trợ POST','METHOD');}
  const url=(process.env.SUPABASE_URL||'').trim().replace(/\/$/,''),key=(process.env.SUPABASE_PUBLISHABLE_KEY||'').trim(),secret=(process.env.SUPABASE_SECRET_KEY||'').trim();
  let legacy=false;try{legacy=JSON.parse(Buffer.from(secret.split('.')[1],'base64url')).role==='service_role'}catch{}
  if(!/^https:\/\/[a-z0-9-]+\.supabase\.co$/i.test(url)||!key||(!secret.startsWith('sb_secret_')&&!legacy))return reply(503,'Chưa cấu hình SUPABASE_SECRET_KEY trên Vercel (chỉ máy chủ).','SERVER_CONFIG');
  const bearer=String(req.headers.authorization||''); if(!/^Bearer [\w.\-]+$/.test(bearer))return reply(401,'Phiên đăng nhập không hợp lệ.','SESSION');
  let body=req.body; if(typeof body==='string'){try{body=JSON.parse(body)}catch{return reply(400,'Dữ liệu không hợp lệ.','INPUT')}}
  const {password,id,revision,reason}=body||{};
  if(typeof password!=='string'||!password||password.length>1024||typeof id!=='string'||!id||id.length>100||!Number.isSafeInteger(revision)||revision<0||typeof reason!=='string'||!reason.trim()||reason.length>300)return reply(400,'Nhập mật khẩu và lý do xóa hợp lệ.','INPUT');
  const call=async(path,method,headers,data)=>{const r=await fetch(url+path,{method,headers:{'Content-Type':'application/json',...headers},...(data===undefined?{}:{body:JSON.stringify(data)}),signal:AbortSignal.timeout(12000),cache:'no-store'});let j={};try{j=await r.json()}catch{}return {ok:r.ok,status:r.status,j};};
  let newToken;
  try{
    const u=await call('/auth/v1/user','GET',{apikey:key,Authorization:bearer});
    if(!u.ok||!u.j.id||!u.j.email)return reply(401,'Phiên đăng nhập hết hạn. Đăng nhập lại.','SESSION');
    // Check permission with the caller's JWT BEFORE checking their password.
    const who=await call('/rest/v1/rpc/mcms_v4_can_manage','POST',{apikey:key,Authorization:bearer},{});
    if(!who.ok||who.j!==true)return reply(403,'Chỉ quản trị và Ban Chủ nhiệm được xóa kinh phí.','ROLE');
    const auth=await call('/auth/v1/token?grant_type=password','POST',{apikey:key},{email:u.j.email,password});
    if(auth.status===429)return reply(429,'Quá nhiều lần xác thực. Vui lòng thử lại sau.','RATE_LIMIT');
    if(!auth.ok||auth.j.user?.id!==u.j.id||!auth.j.access_token){if(auth.status>=500)return reply(503,'Dịch vụ xác thực đang gặp sự cố.','AUTH_UNAVAILABLE');return reply(401,'Mật khẩu xác nhận không đúng hoặc tài khoản không hợp lệ.','BAD_PASSWORD');}
    newToken=auth.j.access_token;
    const headers={apikey:secret,...(legacy?{Authorization:'Bearer '+secret}:{})};
    const result=await call('/rest/v1/rpc/mcms_v4_finance_delete','POST',headers,{p_actor:u.j.id,p_revision:revision,p_id:id,p_reason:reason.trim()});
    if(!result.ok){const m=String(result.j.message||'Không thể xóa giao dịch.');return reply(result.j.code==='40001'?409:result.j.code==='42501'?403:400,m,result.j.code||'DATABASE');}
    return res.status(200).json({ok:true});
  }catch(e){return reply(503,'Mất kết nối dịch vụ. Hãy làm mới để kiểm tra giao dịch trước khi thử lại.','NETWORK');}
  finally{if(newToken){try{await call('/auth/v1/logout?scope=local','POST',{apikey:key,Authorization:'Bearer '+newToken},{})}catch{}}}
}
