export default function handler(req,res){res.setHeader('Cache-Control','no-store');return res.status(410).json({code:'AI_REMOVED',message:'Tính năng báo cáo AI đã ngừng từ MCMS v6.0.'});}
