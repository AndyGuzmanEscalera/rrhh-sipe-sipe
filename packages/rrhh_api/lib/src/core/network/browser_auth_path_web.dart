import 'dart:js_interop';

@JS('institutionalTabSession.scope')
external JSPromise<JSString> _scope();

@JS('institutionalTabSession.discard')
external void discardBrowserAuthSession();

Future<String> browserAuthPath(String legacyPath) async {
  final slot = (await _scope().toDart).toDart;
  final operation = legacyPath.split('/').last;
  return '/auth/tab/$slot/$operation';
}
