import '../../../../core/network/api_exception.dart';

/// Ejecuta [request] y traduce el error a un mensaje para el usuario;
/// `null` si salió bien.
Future<String?> actionError(
  Future<Object?> Function() request, {
  String fallback = 'No se pudo completar. Intenta de nuevo.',
}) async {
  try {
    await request();
    return null;
  } on ArgumentError catch (error) {
    return '${error.message}';
  } on ApiException catch (error) {
    return switch (error.kind) {
      ApiErrorKind.network =>
        'Sin conexión. Revisa tu internet e intenta de nuevo.',
      // 401 aquí es cédula o PIN incorrectos (la sesión se renueva sola).
      ApiErrorKind.unauthorized ||
      ApiErrorKind.forbidden ||
      ApiErrorKind.conflict ||
      ApiErrorKind.notFound ||
      ApiErrorKind.badRequest => error.message ?? fallback,
      _ => fallback,
    };
  } catch (_) {
    return fallback;
  }
}
