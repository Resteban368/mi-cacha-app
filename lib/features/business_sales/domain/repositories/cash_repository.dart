import 'dart:typed_data';

import '../entities/cash_session.dart';

/// PDF del informe de cierres ya descargado.
typedef CashReportFile = ({String name, Uint8List bytes});

/// Datos de un proveedor nuevo (sin `id`) o editado.
typedef SupplierDraft = ({
  String? id,
  String name,
  String? documentId,
  String? phone,
  String? notes,
});

abstract interface class CashRepository {
  Future<CashStatus> current();

  Future<CashSession> open({required int openingCash, String? note});

  /// Corte parcial: cuenta el efectivo sin cerrar la caja.
  Future<CashCut> cut({required int countedCash, String? note});

  Future<CashSession> close({required int countedCash, String? note});

  Future<CashExpense> addExpense({
    required String supplierId,
    required int amount,
    required String method,
    required String concept,
  });

  Future<CashExpense> voidExpense(String id, String reason);

  Future<CashMovement> addMovement({
    required CashMovementType type,
    required int amount,
    required String reason,
  });

  Future<CashMovement> voidMovement(String id, String reason);

  /// Activos por nombre; con [includeInactive] también los desactivados.
  Future<List<Supplier>> suppliers({bool includeInactive = false});

  Future<Supplier> saveSupplier(SupplierDraft draft);

  Future<Supplier> setSupplierActive(String id, bool isActive);

  /// Cierres anteriores, más recientes primero.
  Future<({List<CashSession> items, int total})> history({
    required int page,
    required int pageSize,
  });

  /// Informe en PDF: con un cierre, todo lo del turno; con varios, el resumen.
  /// [shifts]: los ids son turnos de cajero (cajas múltiples), no cierres de
  /// la caja clásica.
  Future<CashReportFile> downloadReport(
    List<String> ids, {
    bool shifts = false,
  });
}
