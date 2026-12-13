import 'dart:convert';

/// Datos del acceso de soporte: el super admin entrando como un negocio. Se
/// reconoce por el campo `imp` del token (la API lo marca; la app no lo
/// necesita para autorizar nada, solo para avisar que es una sesión ajena).
final class SupportAccess {
  const SupportAccess({required this.adminId, required this.expiresAt});

  final String adminId;
  final DateTime expiresAt;

  /// El acceso de soporte del [accessToken], o `null` si es una sesión normal
  /// (o el token no se puede leer).
  static SupportAccess? fromToken(String? accessToken) {
    final parts = accessToken?.split('.');
    if (parts == null || parts.length != 3) return null;
    try {
      final payload =
          jsonDecode(
                utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
              )
              as Map<String, dynamic>;
      final admin = payload['imp'];
      final exp = payload['exp'];
      if (admin is! String || admin.isEmpty || exp is! int) return null;
      return SupportAccess(
        adminId: admin,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(exp * 1000),
      );
    } catch (_) {
      return null;
    }
  }
}
