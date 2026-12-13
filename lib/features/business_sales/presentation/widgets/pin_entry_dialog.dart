import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/employee.dart';

/// Pide la cédula y el PIN del cajero que hace una acción de caja.
/// Devuelve `null` si se cancela. La API es quien valida el PIN.
Future<EmployeeCredentials?> showPinEntryDialog(
  BuildContext context, {
  required String title,
  String? message,
}) => showDialog<EmployeeCredentials>(
  context: context,
  builder: (_) => _PinEntryDialog(title: title, message: message),
);

class _PinEntryDialog extends StatefulWidget {
  const _PinEntryDialog({required this.title, this.message});

  final String title;
  final String? message;

  @override
  State<_PinEntryDialog> createState() => _PinEntryDialogState();
}

class _PinEntryDialogState extends State<_PinEntryDialog> {
  final _document = TextEditingController();
  final _pin = TextEditingController();
  final _pinFocus = FocusNode();
  bool _showPin = false;

  @override
  void dispose() {
    _document.dispose();
    _pin.dispose();
    _pinFocus.dispose();
    super.dispose();
  }

  bool get _valid =>
      Employee.documentPattern.hasMatch(_document.text.trim()) &&
      Employee.pinPattern.hasMatch(_pin.text);

  void _submit() {
    if (!_valid) return;
    Navigator.of(
      context,
    ).pop((documentId: _document.text.trim(), pin: _pin.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('pin-dialog'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      scrollable: true,
      icon: Icon(Icons.badge_outlined, color: AppColors.brandTeal),
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.message ??
                  'Escribe tu cédula y tu PIN de cajero. Así queda registrado '
                      'quién hizo el movimiento.',
              style: AppTypography.bodySm.copyWith(color: AppColors.slate600),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('pin-document'),
              controller: _document,
              autofocus: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(15),
              ],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _pinFocus.requestFocus(),
              decoration: const InputDecoration(
                labelText: 'Cédula',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('pin-code'),
              controller: _pin,
              focusNode: _pinFocus,
              obscureText: !_showPin,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'PIN (4 a 6 dígitos)',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _showPin ? 'Ocultar PIN' : 'Mostrar PIN',
                  onPressed: () => setState(() => _showPin = !_showPin),
                  icon: Icon(
                    _showPin
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('pin-confirm'),
          onPressed: _valid ? _submit : null,
          child: const Text('Continuar'),
        ),
      ],
    );
  }
}
