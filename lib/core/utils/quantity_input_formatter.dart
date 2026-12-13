import 'package:flutter/services.dart';

/// Campo de cantidad que admite decimales (2,5 kg): hasta 6 enteros y 3
/// decimales, con coma o punto. La API guarda 3 decimales.
final quantityInputFormatter = TextInputFormatter.withFunction(
  (previous, next) =>
      RegExp(r'^\d{0,6}([.,]\d{0,3})?$').hasMatch(next.text) ? next : previous,
);
