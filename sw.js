/* Enzzo PWA — service worker único (cliente + admin) */
var CACHE = "enzzo-v3";
var SHELL = [
  "/",
  "/admin",
  "/index.html",
  "/manifest-cliente.webmanifest",
  "/manifest-admin.webmanifest",
  "/icons/icon.svg",
  "/icons/icon-admin.svg",
  "/icons/icon-192.png",
  "/icons/icon-512.png",
  "/icons/icon-maskable-192.png",
  "/icons/icon-maskable-512.png",
  "/icons/icon-admin-192.png",
  "/icons/icon-admin-512.png",
  "/icons/icon-admin-maskable-192.png",
  "/icons/icon-admin-maskable-512.png"
];

self.addEventListener("install", function (e) {
  e.waitUntil(
    caches.open(CACHE).then(function (c) { return c.addAll(SHELL); })
      .then(function () { return self.skipWaiting(); })
  );
});

self.addEventListener("activate", function (e) {
  e.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.map(function (k) {
        return k === CACHE ? null : caches.delete(k);
      }));
    }).then(function () { return self.clients.claim(); })
  );
});

self.addEventListener("fetch", function (e) {
  var url = new URL(e.request.url);
  /* Supabase e qualquer outro domínio: direto, sem cache */
  if (url.origin !== self.location.origin) return;
  if (e.request.method !== "GET") return;

  if (e.request.mode === "navigate") {
    /* network-first; offline cai no shell em cache (/ ou /admin) */
    e.respondWith(
      fetch(e.request).then(function (res) {
        var copy = res.clone();
        caches.open(CACHE).then(function (c) { c.put(e.request, copy); });
        return res;
      }).catch(function () {
        return caches.match(e.request, { ignoreSearch: true })
          .then(function (hit) { return hit || caches.match("/index.html"); });
      })
    );
    return;
  }

  /* assets do shell: cache-first, atualizando em segundo plano */
  e.respondWith(
    caches.match(e.request, { ignoreSearch: true }).then(function (hit) {
      var net = fetch(e.request).then(function (res) {
        if (res && res.ok) {
          var copy = res.clone();
          caches.open(CACHE).then(function (c) { c.put(e.request, copy); });
        }
        return res;
      }).catch(function () { return hit; });
      return hit || net;
    })
  );
});
