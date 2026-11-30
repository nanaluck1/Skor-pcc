/* Service worker Skor PCC — menyimpan aplikasi di HP agar bisa dibuka tanpa internet.
   Setiap kali index.html diperbarui, naikkan angka VERSION supaya HP mengambil versi baru. */
const VERSION = 'skor-pcc-v10';
const APP_FILES = [
  './',
  './index.html',
  './manifest.webmanifest',
  './icon-192.png',
  './icon-512.png',
  './icon-maskable-512.png'
];
const FONT_CACHE = 'skor-pcc-fonts';

self.addEventListener('install', function (event) {
  event.waitUntil(caches.open(VERSION).then(function (c) { return c.addAll(APP_FILES); }).then(function () { return self.skipWaiting(); }));
});

self.addEventListener('activate', function (event) {
  event.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.filter(function (k) { return k !== VERSION && k !== FONT_CACHE; }).map(function (k) { return caches.delete(k); }));
    }).then(function () { return self.clients.claim(); })
  );
});

self.addEventListener('fetch', function (event) {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);

  // Font Google: simpan setelah pertama kali diunduh, lalu pakai dari HP
  if (url.hostname === 'fonts.googleapis.com' || url.hostname === 'fonts.gstatic.com') {
    event.respondWith(
      caches.open(FONT_CACHE).then(function (cache) {
        return cache.match(req).then(function (hit) {
          if (hit) return hit;
          return fetch(req).then(function (res) { if (res && (res.ok || res.type === 'opaque')) cache.put(req, res.clone()); return res; })
            .catch(function () { return new Response('', { status: 503 }); });
        });
      })
    );
    return;
  }

  if (url.origin !== self.location.origin) return;

  // Halaman: coba internet dulu (agar dapat versi terbaru), bila offline pakai simpanan
  if (req.mode === 'navigate') {
    event.respondWith(
      fetch(req).then(function (res) {
        const copy = res.clone();
        caches.open(VERSION).then(function (c) { c.put('./index.html', copy); });
        return res;
      }).catch(function () {
        return caches.match('./index.html');
      })
    );
    return;
  }

  // File lain (ikon, manifest): pakai simpanan dulu
  event.respondWith(caches.match(req).then(function (hit) { return hit || fetch(req); }));
});
