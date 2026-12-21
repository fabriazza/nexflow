const CACHE_NAME = "nexflow-v1";
const SHELL = ["/icon.png", "/icon.svg", "/manifest"];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(SHELL)).then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(keys.filter((key) => key !== CACHE_NAME).map((key) => caches.delete(key)))).then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  if (request.method !== "GET") return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  // Monitor snapshots: network first, fall back to the last cached snapshot.
  if (url.pathname.startsWith("/monitor/") && url.pathname.endsWith("/data")) {
    event.respondWith(
      fetch(request)
        .then((response) => {
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put("monitor-snapshot", copy));
          return response;
        })
        .catch(() => caches.match("monitor-snapshot"))
    );
    return;
  }

  // Monitor page: network first, cache the page, fall back to cached page when offline.
  if (request.mode === "navigate" && url.pathname.startsWith("/monitor/")) {
    event.respondWith(
      fetch(request)
        .then((response) => {
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(request, copy));
          return response;
        })
        .catch(() => caches.match(request))
    );
  }
});
