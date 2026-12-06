// Keeps the page shell so it opens with no signal; prayer times come from the copy saved in localStorage.
const CACHE = "ms-glasses-1";
const SHELL = ["./", "index.html", "app.js", "core.js", "config.js"];
self.addEventListener("install", (e) => e.waitUntil(caches.open(CACHE).then((c) => c.addAll(SHELL)).then(() => self.skipWaiting())));
self.addEventListener("activate", (e) => e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE).map((k) => caches.delete(k))))));
self.addEventListener("fetch", (e) => {
  const url = new URL(e.request.url);
  if (url.origin !== location.origin) return; // the API is never cached here
  e.respondWith(fetch(e.request).catch(() => caches.match(e.request)));
});
