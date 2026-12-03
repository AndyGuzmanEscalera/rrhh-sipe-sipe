import '../../../core/network/browser_auth_path_stub.dart'
    if (dart.library.js_interop) '../../../core/network/browser_auth_path_web.dart';
import '../../../core/network/api_method.dart';
import '../../../core/network/endpoints.dart';
import '../models/auth_response.dart';
import '../models/user_response.dart';
import 'auth_remote.dart';

/// AuthApi: thin wrapper over [ApiMethod] for the auth endpoints.
///
/// Uses the [refreshDio] (configured in ApiClient) for login / refresh /
/// logout, and the [mainDio] for /auth/me.
///
/// The Dio instances are passed in via [ApiMethod] which already routes
/// auth endpoints through the refresh-dio.
class AuthApi implements AuthRemote {
  AuthApi({required ApiMethod mainApi, required ApiMethod refreshApi})
      : _mainApi = mainApi,
        _refreshApi = refreshApi;

  final ApiMethod _mainApi;
  final ApiMethod _refreshApi;
  Future<void> _previousAuthRequest = Future.value();

  Future<T> _withSession<T>(Future<T> Function() request) {
    final next = _previousAuthRequest.then((_) => request());
    _previousAuthRequest =
        next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  /// POST /auth/login
  @override
  Future<AuthResponse> login({
    required String username,
    required String password,
  }) =>
      _withSession(() async {
        final json = await _refreshApi.post(
          await browserAuthPath(Endpoints.authLogin),
          data: {'username': username, 'password': password},
          operation: 'auth.login',
        );
        return AuthResponse.fromJson(json);
      });

  /// POST /auth/refresh.
  ///
  /// Returns the new access token. The browser sends the HttpOnly
  /// refresh cookie automatically.
  @override
  Future<String> refresh() => _withSession(() async {
        final json = await _refreshApi.post(
          await browserAuthPath(Endpoints.authRefresh),
          operation: 'auth.refresh',
        );
        final token = json['access_token'];
        if (token is! String || token.isEmpty) {
          throw StateError('AuthApi.refresh: missing access_token');
        }
        return token;
      });

  /// POST /auth/logout. Best-effort.
  @override
  Future<void> logout() => _withSession(() async {
        try {
          await _refreshApi.post(
            await browserAuthPath(Endpoints.authLogout),
            operation: 'auth.logout',
            allowEmptyBody: true,
          );
        } finally {
          discardBrowserAuthSession();
        }
      });

  /// GET /auth/me.
  @override
  Future<UserResponse> me() async {
    final json = await _mainApi.get(
      Endpoints.authMe,
      operation: 'auth.me',
    );
    return UserResponse.fromJson(json);
  }
}
