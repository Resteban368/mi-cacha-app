import 'session_manager.dart';

/// Cédula y PIN con los que un cajero se identificó.
typedef ShiftCredentials = ({String documentId, String pin});

/// Cajero identificado en cada caja, solo en memoria (nunca en disco).
///
/// Evita pedir el PIN en cada pago a proveedor o ingreso: se pide al abrir
/// el turno y se recuerda mientras haya actividad. Se olvida solo tras
/// [ttl] sin usarse, al entregar o cerrar el turno y al cerrar sesión.
class ShiftIdentities {
  ShiftIdentities([
    SessionManager? session,
    this.ttl = const Duration(minutes: 15),
    DateTime Function()? now,
  ]) : _now = now ?? DateTime.now {
    session?.addListener(() {
      if (session.current == null) clear();
    });
  }

  /// Inactividad tras la que hay que volver a escribir el PIN.
  final Duration ttl;
  final DateTime Function() _now;
  final _entries =
      <String, ({ShiftCredentials who, String? name, DateTime at})>{};

  ({ShiftCredentials who, String? name, DateTime at})? _live(String id) {
    final entry = _entries[id];
    if (entry == null) return null;
    if (_now().difference(entry.at) > ttl) {
      _entries.remove(id);
      return null;
    }
    return entry;
  }

  /// Con quién se identificó la caja [registerId]; `null` si nadie o venció.
  ShiftCredentials? who(String registerId) => _live(registerId)?.who;

  /// Nombre del cajero identificado, para mostrarlo.
  String? nameOf(String registerId) => _live(registerId)?.name;

  /// Recuerda (o renueva) a quien se identificó en [registerId].
  void remember(String registerId, ShiftCredentials who, {String? name}) {
    _entries[registerId] = (
      who: who,
      name: name ?? _entries[registerId]?.name,
      at: _now(),
    );
  }

  void forget(String registerId) => _entries.remove(registerId);

  void clear() => _entries.clear();
}
