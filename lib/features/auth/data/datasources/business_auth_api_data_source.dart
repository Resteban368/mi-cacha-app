import 'package:dio/dio.dart';

import '../../../../core/network/api_config.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/email_credentials.dart';

/// Respuesta del login: token y datos básicos del usuario.
typedef BusinessLoginResponse = ({
  String accessToken,
  String refreshToken,
  String id,
  String displayName,
  String role,
});

abstract interface class BusinessAuthApiDataSource {
  /// `POST /auth/business/login`. Lanza [ApiException].
  Future<BusinessLoginResponse> login(EmailCredentials credentials);

  /// `POST /auth/logout`: revoca el refresh token en el servidor. Lanza
  /// [ApiException] si falla (el caller decide si eso bloquea el logout
  /// local).
  Future<void> logout(String refreshToken);
}

class BusinessAuthApiDataSourceImpl implements BusinessAuthApiDataSource {
  const BusinessAuthApiDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<BusinessLoginResponse> login(EmailCredentials credentials) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/business/login',
        data: {'email': credentials.email, 'password': credentials.password},
        options: Options(extra: {ApiConfig.skipAuth: true}),
      );
      final body = response.data;
      final token = body?['accessToken'];
      final refreshToken = body?['refreshToken'];
      final user = body?['user'];
      if (token is! String ||
          token.isEmpty ||
          refreshToken is! String ||
          refreshToken.isEmpty ||
          user is! Map) {
        throw const ApiException(
          ApiErrorKind.server,
          message: 'Respuesta de login sin token o usuario',
        );
      }
      return (
        accessToken: token,
        refreshToken: refreshToken,
        id: '${user['id'] ?? ''}',
        displayName: '${user['displayName'] ?? ''}',
        role: '${user['role'] ?? ''}',
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  @override
  Future<void> logout(String refreshToken) async {
    try {
      await _dio.post<void>(
        '/auth/logout',
        data: {'refreshToken': refreshToken},
        options: Options(extra: {ApiConfig.skipAuth: true}),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
