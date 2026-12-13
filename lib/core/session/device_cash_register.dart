import 'package:shared_preferences/shared_preferences.dart';

/// Caja asignada a este equipo ("este equipo es la Caja 2"): sus cobros van
/// siempre a ella y no hay que elegirla. Se guarda en el dispositivo.
class DeviceCashRegister {
  const DeviceCashRegister(this._prefs);

  final SharedPreferencesAsync _prefs;

  static const _key = 'device_cash_register_id';

  Future<String?> read() async {
    try {
      return await _prefs.getString(_key);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String? registerId) async {
    try {
      if (registerId == null) {
        await _prefs.remove(_key);
      } else {
        await _prefs.setString(_key, registerId);
      }
    } catch (_) {
      // Sin almacenamiento la asignación dura lo que dure la sesión.
    }
  }
}
