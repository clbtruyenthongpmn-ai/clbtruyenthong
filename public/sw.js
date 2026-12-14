// Cache public, immutable shell assets only. Never cache API or authenticated HTML.
const CACHE='mcms-public-v6-20261214';
const assets=['/offline.html','/icon-192.png','/icon-512.png','/manifest.webmanifest'];
self.addEventListener('install',e=>e.waitUntil(caches.open(CACHE).then(c=>c.addAll(assets)).then(()=>self.skipWaiting())));
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k.startsWith('mcms-public-')&&k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{const u=new URL(e.request.url);if(e.request.method!=='GET'||u.origin!==self.location.origin)return;if(e.request.mode==='navigate'){e.respondWith(fetch(e.request).catch(()=>caches.match('/offline.html')));return}if(assets.includes(u.pathname)&&!u.search)e.respondWith(caches.match(e.request).then(c=>c||fetch(e.request)));});

self.addEventListener("push",e=>e.waitUntil(self.registration.showNotification("MCMS VIP PRO",{body:"Có thông báo CLB chưa đọc. Mở ứng dụng để xem lịch và nội dung cập nhật.",icon:"/icon-192.png",tag:"mcms-notice",data:{url:"/"}})));
self.addEventListener("notificationclick",e=>{e.notification.close();e.waitUntil(self.clients.matchAll({type:"window",includeUncontrolled:true}).then(async cs=>{for(const c of cs)if(new URL(c.url).origin===self.location.origin){await c.focus();return}return self.clients.openWindow("/")}))});
