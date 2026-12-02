// Service worker: makes the app installable and quick to open.
// The page and its settings (index.html, config.js) always come fresh from the internet
// when it answers within 4 seconds, so an update is never missed; the saved copy is used
// only when offline or very slow. Icons and pinned library files are kept once downloaded.
// Data (Supabase) is never cached here.
const CACHE = "attendance-book-v12";
const SHELL = ["./", "./index.html", "./config.js", "./manifest.webmanifest",
  "./icons/icon-blue-192.png", "./icons/icon-blue-512.png", "./icons/apple-touch-icon-blue.png", "./icons/favicon-blue-32.png"];
const STATIC_HOSTS = ["cdnjs.cloudflare.com", "cdn.jsdelivr.net", "fonts.googleapis.com", "fonts.gstatic.com"];

self.addEventListener("install", e => {
  e.waitUntil(caches.open(CACHE)
    .then(c => c.addAll(SHELL.map(u => new Request(u, { cache: "reload" }))))
    .then(() => self.skipWaiting()));
});
self.addEventListener("activate", e => {
  e.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k !== CACHE).map(k => caches.delete(k))))
    .then(() => self.clients.claim()));
});

function fromNetworkFirst(req) {
  return caches.open(CACHE).then(c => {
    const net = fetch(req, { cache: "no-store" }).then(res => { if (res.ok) c.put(req, res.clone()); return res; });
    const slow = new Promise(resolve => setTimeout(resolve, 4000));
    return Promise.race([net, slow.then(() => c.match(req, { ignoreSearch: true }))])
      .then(r => r || net)
      .catch(() => c.match(req, { ignoreSearch: true }).then(r => r || c.match("./index.html")));
  });
}

self.addEventListener("fetch", e => {
  if (e.request.method !== "GET") return;
  const url = new URL(e.request.url);
  if (STATIC_HOSTS.includes(url.hostname)) { // cache first: these files never change
    e.respondWith(caches.match(e.request).then(hit => hit || fetch(e.request).then(res => {
      if (res.ok || res.type === "opaque") { const copy = res.clone(); caches.open(CACHE).then(c => c.put(e.request, copy)); }
      return res;
    })));
    return;
  }
  if (url.origin !== self.location.origin) return; // Supabase and everything else: untouched
  const page = e.request.mode === "navigate" || /(\/|index\.html|config\.js|manifest\.webmanifest)$/.test(url.pathname);
  if (page) { e.respondWith(fromNetworkFirst(e.request)); return; }
  // icons and other files: saved copy first, refreshed in the background
  e.respondWith(caches.open(CACHE).then(async c => {
    const hit = await c.match(e.request, { ignoreSearch: true });
    const net = fetch(e.request).then(res => { if (res.ok) c.put(e.request, res.clone()); return res; });
    if (hit) { e.waitUntil(net.catch(() => {})); return hit; }
    return net.catch(() => c.match("./index.html"));
  }));
});
