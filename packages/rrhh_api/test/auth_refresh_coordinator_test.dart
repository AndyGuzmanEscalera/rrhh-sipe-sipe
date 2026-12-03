import 'dart:async';

import 'package:rrhh_api/rrhh_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a delayed refresh cannot replace a new session', () async {
    final tokens = AuthTokenStore()..startSession('first-user');
    final delayed = Completer<String>();
    var ended = false;
    final coordinator = AuthRefreshCoordinator(
      refreshTokens: () => delayed.future,
      tokenStore: tokens,
      onSessionEnded: () => ended = true,
    );

    final first = tokens.generation;
    final refresh = coordinator.refresh(generation: first);
    tokens.clear();
    tokens.startSession('second-user');
    delayed.complete('first-user-rotated');

    expect(await refresh, isNull);
    expect(await coordinator.refresh(generation: first), isNull);
    expect(tokens.accessToken, 'second-user');
    expect(ended, isFalse);
  });

  group('AuthRefreshCoordinator', () {
    test('concurrent refresh calls execute refreshFn only once', () async {
      var refreshCalls = 0;
      final tokenStore = AuthTokenStore();
      final coordinator = AuthRefreshCoordinator(
        refreshTokens: () async {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return 'rotated-token';
        },
        tokenStore: tokenStore,
        onSessionEnded: () {},
      );

      final results = await Future.wait([
        coordinator.refresh(),
        coordinator.refresh(),
        coordinator.refresh(),
      ]);

      expect(refreshCalls, 1);
      expect(results, everyElement('rotated-token'));
      expect(tokenStore.accessToken, 'rotated-token');
    });
  });
}
