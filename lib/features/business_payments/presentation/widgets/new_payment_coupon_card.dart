import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../business_reservations/domain/entities/reservation.dart';
import '../bloc/new_payment/new_payment_bloc.dart';

/// Bonos del cliente en "Nuevo pago". El cupón no es dinero: se redime sobre
/// una reserva (lo exige la API) y lo que quede se cobra con cualquier método.
class NewPaymentCouponCard extends StatelessWidget {
  const NewPaymentCouponCard({
    super.key,
    required this.state,
    required this.onUse,
    required this.onRetry,
  });

  final NewPaymentState state;
  final ValueChanged<Reservation> onUse;
  final VoidCallback onRetry;

  /// Por qué no se puede usar un bono ahora; `null` si se puede.
  String? get _blockedReason {
    final reservation = state.selectedReservation;
    if (reservation == null) {
      final noReservations =
          state.targetMode == PaymentTargetMode.customer &&
          state.customerReservationsStatus == EntitySearchStatus.ready &&
          state.customerReservations.isEmpty;
      return noReservations
          ? 'Este cliente no tiene reservas con saldo pendiente.'
          : 'Elige una reserva para aplicar el cupón.';
    }
    if (reservation.couponPayments.any((c) => !c.voided)) {
      return 'Esta reserva ya usó un cupón.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (state.couponsStatus == EntitySearchStatus.failure) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('new-payment-coupons-retry'),
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('No pudimos cargar los cupones. Reintentar'),
        ),
      );
    }
    final coupons = state.earnedCoupons;
    final reason = _blockedReason;
    final subtle = AppTypography.bodySm.copyWith(color: AppColors.slate600);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          coupons.length == 1
              ? 'Tiene 1 cupón disponible'
              : 'Tiene ${coupons.length} cupones disponibles',
          style: AppTypography.labelMd.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        for (final customerCoupon in coupons)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              '${customerCoupon.coupon.name} · '
              '${customerCoupon.coupon.rewardDescription}',
              style: subtle,
            ),
          ),
        const SizedBox(height: 8),
        if (reason != null)
          Text(
            reason,
            key: const Key('new-payment-coupon-blocked'),
            style: subtle,
          )
        else
          OutlinedButton.icon(
            key: const Key('new-payment-use-coupon'),
            onPressed: state.isRefreshingAfterCoupon || state.isSubmitting
                ? null
                : () => onUse(state.selectedReservation!),
            icon: const Icon(Icons.confirmation_number_outlined, size: 18),
            label: const Text('Usar cupón'),
          ),
      ],
    );
  }
}
