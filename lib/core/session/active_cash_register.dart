import 'session_manager.dart';

/// Caja con cajero que está atendiendo este dispositivo: los cobros que se
/// registren aquí (ventas y pagos) van a ella.
///
/// Solo importa si el negocio usa varias cajas a la vez; con una sola
/// abierta la API la detecta sola, y sin cajas se queda en `null` (caja
/// única de siempre). Se olvida al cerrar sesión.
class ActiveCashRegister {
  ActiveCashRegister([SessionManager? session]) {
    session?.addListener(() {
      if (session.current == null) id = null;
    });
  }

  /// `id` de la caja, o `null` para dejar que la API decida.
  String? id;
}
