import 'package:equatable/equatable.dart';

import 'cash_shift.dart';

/// Caja física del negocio (Caja 1, Barra…) atendida por cajeros con PIN.
class CashRegister extends Equatable {
  const CashRegister({
    required this.id,
    required this.name,
    this.isActive = true,
    this.open = false,
  });

  static const maxName = 60;

  final String id;
  final String name;
  final bool isActive;

  /// Tiene una apertura en curso (con o sin cajero en turno).
  final bool open;

  @override
  List<Object?> get props => [id, name, isActive, open];
}

/// Estado en vivo de una caja.
class CashRegisterCurrent extends Equatable {
  const CashRegisterCurrent({
    required this.register,
    this.activeShift,
    this.waitingForPickup = false,
  });

  final CashRegister register;

  /// El turno en curso, o `null` si está cerrada o esperando relevo.
  final CashShift? activeShift;

  /// Abierta pero sin cajero: alguien entregó el turno (cierre parcial).
  final bool waitingForPickup;

  /// Se pueden registrar cobros en ella.
  bool get canCharge => activeShift != null;

  @override
  List<Object?> get props => [register, activeShift, waitingForPickup];
}

/// Una apertura de caja hasta su cierre final, con todos sus turnos.
class CashRegisterSession extends Equatable {
  const CashRegisterSession({
    required this.id,
    required this.registerId,
    required this.registerName,
    required this.openedAt,
    this.closedAt,
    this.shifts = const [],
  });

  final String id;
  final String registerId;
  final String registerName;
  final DateTime openedAt;
  final DateTime? closedAt;
  final List<CashShift> shifts;

  /// Diferencia del arqueo sumando todos los turnos cerrados.
  int get difference => shifts.fold(0, (s, t) => s + (t.difference ?? 0));

  /// Todo lo cobrado en la apertura.
  int get collected => shifts.fold(0, (s, t) => s + t.collected);

  @override
  List<Object?> get props => [
    id,
    registerId,
    registerName,
    openedAt,
    closedAt,
    shifts,
  ];
}
