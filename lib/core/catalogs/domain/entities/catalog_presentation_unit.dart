import 'package:equatable/equatable.dart';

/// Unidad de presentación de un producto (unidad, litro, kg…): catálogo que
/// administra Mi Cancha, retornado por `GET /api/v1/catalogs`.
class CatalogPresentationUnit extends Equatable {
  const CatalogPresentationUnit({
    required this.id,
    required this.code,
    required this.name,
    required this.abbreviation,
    this.sortOrder = 0,
  });

  /// La de por defecto, mientras no se sepa otra (productos sin unidad).
  static const unidad = CatalogPresentationUnit(
    id: '',
    code: 'UNIDAD',
    name: 'Unidad',
    abbreviation: 'und',
  );

  final String id;

  /// Código estable (`UNIDAD`, `KILOGRAMO`…).
  final String code;

  /// Nombre para mostrar (`Kilogramo`).
  final String name;

  /// Símbolo corto que va junto a la cantidad (`kg`, `L`, `und`).
  final String abbreviation;
  final int sortOrder;

  factory CatalogPresentationUnit.fromJson(Map<String, dynamic> json) =>
      CatalogPresentationUnit(
        id: json['id'] as String? ?? '',
        code: json['code'] as String? ?? 'UNIDAD',
        name: json['name'] as String? ?? 'Unidad',
        abbreviation: json['abbreviation'] as String? ?? 'und',
        sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      );

  @override
  List<Object?> get props => [id, code, name, abbreviation, sortOrder];
}
