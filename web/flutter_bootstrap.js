{{flutter_js}}
{{flutter_build_config}}

(async () => {
  const buildId = '__RRHH_BUILD_ID__';
  const legacyWorker = new URL('flutter_service_worker.js', document.baseURI).href;
  try {
    const registration = await navigator.serviceWorker?.getRegistration(document.baseURI);
    if ([registration?.active, registration?.waiting, registration?.installing]
        .some((worker) => worker && worker.scriptURL.split('?')[0] === legacyWorker)) {
      await registration.unregister();
      await Promise.all(['flutter-app-cache', 'flutter-temp-cache', 'flutter-app-manifest']
        .map((name) => caches.delete(name)));
    }
  } catch (_) {
    // Private browsing can disable Cache Storage; runtime files still use a fresh URL.
  }
  const url = new URL(location.href);
  if (url.searchParams.has('__rrhh_update')) {
    url.searchParams.delete('__rrhh_update');
    history.replaceState(history.state, '', url);
  }
  for (const build of _flutter.buildConfig.builds) {
    if (build.mainJsPath) {
      const main = new URL(build.mainJsPath, document.baseURI);
      main.searchParams.set('rrhh_build', buildId);
      build.mainJsPath = main.href;
    }
  }
  await _flutter.loader.load();
})();
