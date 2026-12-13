import 'package:dio/dio.dart';

import '../session/session_manager.dart';
import '../session/write_access.dart';
import 'api_config.dart';

/// Cliente HTTP de la API con el token de la sesión, manejo de 401 y del
/// modo solo lectura (403 `SUBSCRIPTION_INACTIVE`, `SUBSCRIPTION_EXPIRED`
/// o `TRIAL_EXPIRED`).
Dio buildApiClient(SessionManager session, [WriteAccess? writeAccess]) {
  final dio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: ApiConfig.connectTimeout,
      receiveTimeout: ApiConfig.receiveTimeout,
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    ),
  );
  dio.interceptors.add(AuthInterceptor(dio, session, writeAccess));
  return dio;
}

/// Adjunta `Authorization: Bearer <token>`. Si una petición autenticada
/// recibe 401, intenta renovar la sesión con `POST /auth/refresh` y
/// reintenta la petición una sola vez; si el refresh también falla, da la
/// sesión por vencida (el router vuelve al login). Un 403
/// `SUBSCRIPTION_INACTIVE`, `SUBSCRIPTION_EXPIRED` o `TRIAL_EXPIRED` pasa la
/// app a solo lectura.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._dio, this._session, [this._writeAccess]);

  final Dio _dio;
  final SessionManager _session;
  final WriteAccess? _writeAccess;

  static const subscriptionInactive = 'SUBSCRIPTION_INACTIVE';

  /// Plan de pago vencido y fuera de los días de gracia.
  static const subscriptionExpired = 'SUBSCRIPTION_EXPIRED';

  /// Prueba gratuita vencida.
  static const trialExpired = 'TRIAL_EXPIRED';

  /// Códigos 403 que pasan la app a solo lectura.
  static const readOnlyCodes = {
    subscriptionInactive,
    subscriptionExpired,
    trialExpired,
  };

  /// Marca en `Options.extra` para no reintentar dos veces la misma petición.
  static const _isRefreshRetry = 'isRefreshRetry';

  /// Un solo refresh en vuelo: el refresh token es de un solo uso, así que
  /// peticiones concurrentes que vencen a la vez deben esperar el mismo.
  Future<bool>? _refreshing;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _session.accessToken;
    if (token != null && options.extra[ApiConfig.skipAuth] != true) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final requestOptions = err.requestOptions;
    final sentToken = requestOptions.headers.containsKey('Authorization');
    final isRetry = requestOptions.extra[_isRefreshRetry] == true;
    final response = err.response;
    if (response?.statusCode == 401 && sentToken && !isRetry) {
      if (await _refresh()) {
        requestOptions.headers['Authorization'] =
            'Bearer ${_session.accessToken}';
        requestOptions.extra[_isRefreshRetry] = true;
        try {
          return handler.resolve(await _dio.fetch<dynamic>(requestOptions));
        } on DioException catch (retryError) {
          return handler.next(retryError);
        }
      }
      await _session.expire();
      return handler.next(err);
    }
    final isInactivePlan = switch (response?.data) {
      {'code': final String code} => readOnlyCodes.contains(code),
      _ => false,
    };
    if (response?.statusCode == 403 && isInactivePlan) {
      _writeAccess?.update(canWrite: false);
    }
    handler.next(err);
  }

  Future<bool> _refresh() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    final refreshToken = _session.refreshToken;
    if (refreshToken == null) return false;
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
        options: Options(extra: {ApiConfig.skipAuth: true}),
      );
      final body = response.data;
      final newAccessToken = body?['accessToken'];
      final newRefreshToken = body?['refreshToken'];
      if (newAccessToken is! String ||
          newAccessToken.isEmpty ||
          newRefreshToken is! String ||
          newRefreshToken.isEmpty) {
        return false;
      }
      await _session.updateTokens(
        accessToken: newAccessToken,
        refreshToken: newRefreshToken,
      );
      return true;
    } on DioException {
      return false;
    }
  }
}
