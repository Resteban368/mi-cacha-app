import 'package:equatable/equatable.dart';

import 'catalog_amenity.dart';
import 'catalog_court_surface.dart';
import 'catalog_payment_method.dart';
import 'catalog_presentation_unit.dart';

/// Catálogos de la plataforma retornados por `GET /api/v1/catalogs`.
class AppCatalogs extends Equatable {
  const AppCatalogs({
    required this.amenities,
    required this.paymentMethods,
    this.courtSurfaces = const [],
    this.presentationUnits = const [],
  });

  final List<CatalogAmenity> amenities;
  final List<CatalogPaymentMethod> paymentMethods;
  final List<CatalogCourtSurface> courtSurfaces;

  /// Unidades en las que se presenta un producto (unidad, litro, kg…).
  final List<CatalogPresentationUnit> presentationUnits;

  factory AppCatalogs.fromJson(Map<String, dynamic> json) => AppCatalogs(
    amenities: [
      for (final item in (json['amenities'] as List<dynamic>? ?? const []))
        CatalogAmenity.fromJson(item as Map<String, dynamic>),
    ],
    paymentMethods: [
      for (final item in (json['paymentMethods'] as List<dynamic>? ?? const []))
        CatalogPaymentMethod.fromJson(item as Map<String, dynamic>),
    ],
    courtSurfaces: [
      for (final item in (json['courtSurfaces'] as List<dynamic>? ?? const []))
        CatalogCourtSurface.fromJson(item as Map<String, dynamic>),
    ],
    presentationUnits: [
      for (final item
          in (json['presentationUnits'] as List<dynamic>? ?? const []))
        CatalogPresentationUnit.fromJson(item as Map<String, dynamic>),
    ],
  );

  @override
  List<Object?> get props => [
    amenities,
    paymentMethods,
    courtSurfaces,
    presentationUnits,
  ];
}
