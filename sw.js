/* Rutas · abre aunque no haya señal. Primero la red (siempre lo último); si falla o tarda más de 4 segundos, la copia. */
var VERSION = 'rutas-v0.1';
var ARCHIVOS = ['./', 'css/rutas.css?v=0.1', 'js/vendor/supabase-2.120.0.js', 'js/conexion.js?v=0.1', 'js/ui.js?v=0.1', 'js/app.js?v=0.1',
  'fuentes/inter.woff2', 'fuentes/autonomia-mono-600-a-redonda.woff2', 'manifest.json', 'icons/icono-192.png'];
self.addEventListener('install', function (e) { e.waitUntil(caches.open(VERSION).then(function (c) { return c.addAll(ARCHIVOS); }).then(function () { return self.skipWaiting(); })); });
self.addEventListener('activate', function (e) {
  e.waitUntil(caches.keys().then(function (k) { return Promise.all(k.filter(function (x) { return /^rutas-/.test(x) && x !== VERSION; }).map(function (x) { return caches.delete(x); })); }).then(function () { return self.clients.claim(); }));
});
self.addEventListener('fetch', function (e) {
  var u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.origin !== location.origin || u.searchParams.has('nv') || u.searchParams.has('token_hash') || /\/plataforma\//.test(u.pathname)) return;
  var pagina = e.request.mode === 'navigate';
  function copia() { return caches.open(VERSION).then(function (c) { return c.match(pagina ? './' : e.request); }); }
  var red = fetch(e.request).then(function (r) {
    if (r.ok) { var x = r.clone(); caches.open(VERSION).then(function (c) { c.put(pagina ? './' : e.request, x); }); }
    return r;
  });
  e.respondWith(Promise.race([red, new Promise(function (ok) { setTimeout(ok, 4000); }).then(copia).then(function (c) { return c || red; })])
    .catch(function () { return copia().then(function (c) { return c || Response.error(); }); }));
});
