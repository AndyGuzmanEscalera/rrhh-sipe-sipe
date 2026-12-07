// Replaces the legacy Flutter worker. This worker never caches or intercepts requests.
self.addEventListener('install', (event) => event.waitUntil(self.skipWaiting()));
self.addEventListener('activate', (event) => event.waitUntil((async () => {
  try {
    await Promise.all(['flutter-app-cache', 'flutter-temp-cache', 'flutter-app-manifest']
      .map((name) => caches.delete(name)));
  } finally {
    await self.registration.unregister();
  }
})()));
