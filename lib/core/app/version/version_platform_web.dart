// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:html' as html;

List<Stream<void>> get versionFocusEvents => [
      html.window.onFocus.map<void>((_) {}),
      html.document.onVisibilityChange
          .where((_) => html.document.visibilityState == 'visible')
          .map<void>((_) {}),
    ];

Future<String?> readPublishedVersion() async {
  final url = Uri.parse(html.document.baseUri ?? html.window.location.href)
      .resolve('version.json')
      .replace(queryParameters: {
    'rrhh_check': DateTime.now().microsecondsSinceEpoch.toString()
  });
  final result = await html.HttpRequest.request(url.toString(),
      requestHeaders: {
        'Cache-Control': 'no-cache',
        'Accept': 'application/json'
      }).timeout(const Duration(seconds: 10));
  return result.responseText;
}

void reloadWebBuild(String buildId) {
  final url = Uri.parse(html.window.location.href);
  final next = url.replace(queryParameters: {
    ...url.queryParametersAll,
    '__rrhh_update': buildId,
  });
  // Reload keeps the tab's session lease. The new bootstrap removes the marker.
  html.window.history
      .replaceState(html.window.history.state, '', next.toString());
  html.window.location.reload();
}
