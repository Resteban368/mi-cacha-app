import 'package:equatable/equatable.dart';

/// Cajero del negocio: se identifica con su cédula y un PIN para abrir,
/// entregar o cerrar una caja. No se borra: se desactiva.
class Employee extends Equatable {
  const Employee({
    required this.id,
    required this.name,
    required this.documentId,
    this.isActive = true,
  });

  static const maxName = 120;

  /// Cédula: solo números, de 5 a 15 dígitos (como la valida la API).
  static final documentPattern = RegExp(r'^[0-9]{5,15}$');

  /// PIN: de 4 a 6 dígitos.
  static final pinPattern = RegExp(r'^[0-9]{4,6}$');

  final String id;
  final String name;
  final String documentId;
  final bool isActive;

  @override
  List<Object?> get props => [id, name, documentId, isActive];
}

/// Quién hace una acción de caja: cédula + PIN del cajero.
typedef EmployeeCredentials = ({String documentId, String pin});
