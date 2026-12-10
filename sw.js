/* Sunday School Notes: service worker.
   Shows notifications sent by the class site and opens the right tab when one is tapped. */

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) => event.waitUntil(self.clients.claim()));

self.addEventListener("push", (event) => {
  let data = {};
  try { data = event.data ? event.data.json() : {}; }
  catch (_) { data = { body: event.data ? event.data.text() : "" }; }
  const title = data.title || "Sunday School";
  event.waitUntil(self.registration.showNotification(title, {
    body: data.body || "",
    icon: "icons/icon-192.png",
    badge: "icons/icon-192.png",
    tag: data.tag || undefined,          // a newer chat message replaces the older one
    renotify: !!data.tag,
    data: { url: data.url || "" },
  }));
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const target = new URL(self.registration.scope);
  target.hash = (event.notification.data && event.notification.data.url) || "";
  event.waitUntil((async () => {
    const wins = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    for (const w of wins) {
      if (w.url.startsWith(self.registration.scope)) {
        try { await w.navigate(target.href); } catch (_) {}
        return w.focus();
      }
    }
    return self.clients.openWindow(target.href);
  })());
});
