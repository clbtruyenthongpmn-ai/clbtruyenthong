// Plain deterministic report logic; no AI, no external requests.
export const numberVN=x=>new Intl.NumberFormat('vi-VN',{maximumFractionDigits:0}).format(Number(x)||0);
const count=x=>String(Math.max(0,Number(x)||0)).padStart(2,'0');
const percent=x=>new Intl.NumberFormat('vi-VN',{minimumFractionDigits:2,maximumFractionDigits:2}).format(x)+'%';
const dateVN=x=>{if(!/^\d{4}-\d{2}-\d{2}$/.test(x||''))throw Error('Ngày báo cáo không hợp lệ');const [y,m,d]=x.split('-');return `${d}/${m}/${y}`};
const signedDate=x=>{const [d,m,y]=dateVN(x).split('/');return `Mỹ Ngãi, ngày ${d} tháng ${m} năm ${y}`};
export function reportValues(s,{from='',to,signDate,number='',signer='Ngô Tín Nhiệm'}={}){
 if(!to||!signDate||from&&from>to)throw Error('Kỳ báo cáo không hợp lệ');
 const a=Math.max(0,Number(s.activities)||0),done=Math.min(a,Math.max(0,Number(s.completed)||0)),left=a-done,cancelled=Math.min(left,Math.max(0,Number(s.cancelled)||0));
 const f=s.finance||{},opening=Number(f.opening)||0,income=Number(f.income)||0,expense=Number(f.expense)||0,balance=opening+income-expense;
 const period=from?`từ ngày ${dateVN(from)} đến ngày ${dateVN(to)}`:`đến ngày ${dateVN(to)}`;
 const stats= `${count(s.members)} thành viên, ${count(s.departments)} ban chuyên môn`;
 return {
 NUMBER:'Số: '+(number.trim()||'…')+'/CLB',SIGN_DATE:signedDate(signDate),SIGNER:signer.trim()||'Ngô Tín Nhiệm',
 INTRO:`Trên cơ sở số liệu tổng hợp từ phần mềm quản lý MCMS ${period}, Câu lạc bộ (CLB) Truyền thông Đoàn phường Mỹ Ngãi báo cáo kết quả hoạt động, công tác tổ chức, quản lý nguồn lực và đề ra phương hướng, nhiệm vụ trong thời gian tới như sau:`,
 ORG:`Tại thời điểm lập báo cáo, CLB có ${stats} được ghi nhận trên hệ thống. Đây là cơ sở để phân công nhiệm vụ truyền thông, phát huy tinh thần xung kích, sáng tạo của đoàn viên, thanh niên trong thực hiện nhiệm vụ của tổ chức Đoàn tại địa phương.`,
 ORG2:'Việc tổ chức các ban chuyên môn tạo cơ sở cho phân công nhiệm vụ theo năng lực, sở trường, nâng cao tính phối hợp và trách nhiệm của từng thành viên. Cần tiếp tục kiện toàn cơ chế điều hành, xác định rõ trách nhiệm của từng ban, gắn nhiệm vụ được giao với kết quả thực hiện cụ thể.',
 ACTIVITY:a?`Theo dữ liệu trên hệ thống MCMS, CLB ghi nhận ${count(a)} hoạt động trong phạm vi tổng hợp, trong đó ${count(done)} hoạt động được cập nhật trạng thái hoàn thành, đạt tỷ lệ ${percent(done/a*100)}. Có ${count(left)} hoạt động chưa được ghi nhận hoàn thành${cancelled?`, bao gồm ${count(cancelled)} hoạt động đã hủy`:''}; cần rà soát, đối chiếu với tình hình thực hiện thực tế.`:'Trong phạm vi tổng hợp, hệ thống chưa ghi nhận hoạt động. Cần đối chiếu với hồ sơ thực tế và cập nhật đầy đủ dữ liệu hoạt động.',
 PRODUCT:`Về sản phẩm chuyên môn, hệ thống ghi nhận ${count(s.products)} sản phẩm trong phạm vi tổng hợp. Cần tiếp tục hoàn thiện hồ sơ sản phẩm, gắn kết quả đầu ra với từng nhiệm vụ và cập nhật thông tin nghiệm thu, sử dụng sản phẩm.`,
 EQUIPMENT:`Tại thời điểm lập báo cáo, CLB có ${count(s.equipment)} đơn vị thiết bị được ghi nhận trên hệ thống. Để phát huy hiệu quả nguồn lực hiện có, cần chú trọng kiểm kê, phân loại, theo dõi tình trạng sử dụng; thực hiện bàn giao, thu hồi và bảo quản thiết bị theo trách nhiệm được phân công.`,
 OPENING:numberVN(opening),INCOME:numberVN(income),EXPENSE:numberVN(expense),BALANCE:numberVN(balance),
 FINANCE:`${income>0?`Tổng chi bằng ${percent(expense/income*100)} tổng thu trong kỳ; `:'Trong kỳ không ghi nhận khoản thu đã ghi sổ; '}số dư cuối kỳ là ${numberVN(balance)} đồng. Số liệu tổng hợp được cân đối theo công thức tồn đầu kỳ cộng thu, trừ chi. Cần đối chiếu sổ sách, chứng từ trước khi xác nhận quyết toán; chủ động xây dựng dự toán, cân đối nguồn lực với nhiệm vụ chi.`,
 AWARD:Number(s.awards)>0?`Trong phạm vi tổng hợp, hệ thống ghi nhận ${count(s.awards)} trường hợp khen thưởng đã được phê duyệt. Cần tiếp tục theo dõi, đánh giá kết quả thực hiện nhiệm vụ và ghi nhận đóng góp của thành viên theo quy định.`:'Trong phạm vi tổng hợp, hệ thống chưa ghi nhận trường hợp khen thưởng đã được phê duyệt. Cần quan tâm theo dõi, đánh giá mức độ tham gia và kết quả thực hiện nhiệm vụ, kịp thời đề xuất biểu dương, khen thưởng theo quy định và điều kiện thực tế.',
 ADVANTAGE:'Việc tập hợp dữ liệu tổ chức, hoạt động, sản phẩm, thiết bị và tài chính trên hệ thống MCMS tạo nền tảng cho công tác quản lý, theo dõi tiến độ và tổng hợp báo cáo. Cần đối chiếu với hồ sơ thực tế khi đánh giá kết quả hoạt động.',
 LIMITATION:`${left?`Còn ${count(left)} hoạt động chưa được ghi nhận hoàn thành${cancelled?` (gồm ${count(cancelled)} hoạt động đã hủy)`:''}. `:''}Dữ liệu tổng hợp chưa đủ căn cứ để đánh giá toàn diện chất lượng sản phẩm, tình trạng thiết bị và hiệu quả hoạt động thực tế; cần rà soát và cập nhật bổ sung.`,
 CAUSE:'Cần đối chiếu giữa dữ liệu trên phần mềm với hồ sơ, kết quả thực hiện nhiệm vụ thực tế; làm rõ các trường hợp chưa cập nhật trạng thái hoàn thành, khó khăn trong phân công, phối hợp và huy động nguồn lực. Số liệu tổng hợp chưa đủ căn cứ để kết luận nguyên nhân cụ thể.',
 NEXT1:`1. Tiếp tục củng cố tổ chức, phát huy vai trò của ${count(s.departments)} ban chuyên môn; phân công nhiệm vụ phù hợp năng lực thành viên, đề cao tinh thần trách nhiệm, chủ động và phối hợp trong thực hiện công việc.`,
 NEXT2:left?`2. Rà soát ${count(left)} hoạt động chưa được cập nhật hoàn thành${cancelled?`, phân biệt ${count(cancelled)} hoạt động đã hủy`:''}; xác định rõ tiến độ, người phụ trách, thời hạn và kết quả cần đạt. Thường xuyên cập nhật tình hình thực hiện trên hệ thống MCMS.`:'2. Rà soát hồ sơ hoạt động, xây dựng kế hoạch và phân công nhiệm vụ cụ thể; thường xuyên cập nhật tình hình thực hiện trên hệ thống MCMS.',
 NEXT3:'3. Nâng cao chất lượng sản phẩm truyền thông, chú trọng tính chính xác, kịp thời, sáng tạo và phù hợp định hướng tuyên truyền của Đoàn phường; tăng cường bồi dưỡng kỹ năng viết tin, bài, chụp ảnh, quay dựng video và thiết kế đồ họa cho thành viên.',
 NEXT4:'4. Thực hiện kiểm kê, quản lý và sử dụng hiệu quả thiết bị; xây dựng dự toán kinh phí phù hợp, thực hiện công khai thu, chi, lưu giữ chứng từ và định kỳ đối chiếu số liệu tài chính.',
 NEXT5:'5. Duy trì công tác đánh giá, sơ kết, tổng kết; kịp thời ghi nhận đóng góp của thành viên, đề xuất biểu dương, khen thưởng và tăng cường ứng dụng chuyển đổi số trong quản lý, điều hành CLB.',
 CONCLUSION:`Trên đây là báo cáo tổng kết kết quả hoạt động của CLB Truyền thông Đoàn phường Mỹ Ngãi ${period} và phương hướng, nhiệm vụ thời gian tới. CLB kính báo cáo Ban Thường vụ Đoàn phường Mỹ Ngãi xem xét, chỉ đạo./.`
 };
}
const xesc=v=>String(v??'').replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g,'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&apos;'}[c])).replace(/\r?\n/g,'</w:t><w:br/><w:t xml:space="preserve">');
export function fillReportParts(template,values){
 const p={...template};p['word/document.xml']=p['word/document.xml'].replace(/\[\[MCMS_([A-Z0-9_]+)\]\]/g,(_,k)=>{if(!(k in values))throw Error('Thiếu trường mẫu báo cáo: '+k);return xesc(values[k])});
 return p;
}
