import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/contact_launcher.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/coupon.dart';
import '../bloc/coupon_detail_cubit.dart';
import 'coupon_labels.dart';

/// Muestra la lista de clientes que han redimido un cupón en un modal bottom sheet
/// con diseño de precisión operativa.
Future<void> showCouponRedemptionsSheet(
  BuildContext context, {
  required Coupon coupon,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (modalContext) {
      return BlocProvider(
        create: (_) => sl<CouponDetailCubit>()..load(coupon.id),
        child: _CouponRedemptionsSheetContent(coupon: coupon),
      );
    },
  );
}

class _CouponRedemptionsSheetContent extends StatefulWidget {
  const _CouponRedemptionsSheetContent({required this.coupon});

  final Coupon coupon;

  @override
  State<_CouponRedemptionsSheetContent> createState() =>
      _CouponRedemptionsSheetContentState();
}

class _CouponRedemptionsSheetContentState
    extends State<_CouponRedemptionsSheetContent> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CouponCard> _filterCards(List<CouponCard> cards) {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return cards;
    return cards.where((c) {
      final nameMatches = c.customerName.toLowerCase().contains(query);
      final phoneMatches = c.customerPhone
          .replaceAll(RegExp(r'\D'), '')
          .contains(query);
      return nameMatches || phoneMatches;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark;
    final media = MediaQuery.of(context);
    final bottomInset = media.padding.bottom;
    final maxHeight = media.size.height * 0.88;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.slate300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _Header(
            coupon: widget.coupon,
            onOpenDetail: () {
              Navigator.of(context).pop();
              context.push(
                AppRoutes.businessCouponDetailPath(widget.coupon.id),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: 'Buscar cliente por nombre o teléfono...',
                hintStyle: AppTypography.bodyMd.copyWith(
                  color: AppColors.slate400,
                ),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.outlineVariant),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.outlineVariant),
                ),
              ),
            ),
          ),
          Divider(height: 1, color: AppColors.outlineVariant),
          Expanded(
            child: BlocBuilder<CouponDetailCubit, CouponDetailState>(
              builder: (context, state) {
                if (state.load == CouponDetailLoad.loading ||
                    (state.cardsLoading && state.cards.isEmpty)) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                if (state.load == CouponDetailLoad.failure ||
                    state.cardsFailed) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 40,
                            color: AppColors.error,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No pudimos cargar los clientes redimidos.',
                            style: AppTypography.bodyMd.copyWith(
                              color: AppColors.slate700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            onPressed: () =>
                                context.read<CouponDetailCubit>().retryCards(),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final visibleCards = _filterCards(state.cards);

                if (visibleCards.isEmpty) {
                  return _EmptyState(
                    hasSearchQuery: _searchQuery.isNotEmpty,
                    couponName: widget.coupon.name,
                  );
                }

                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 20),
                  itemCount:
                      visibleCards.length +
                      (state.hasMore && _searchQuery.isEmpty ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (index == visibleCards.length) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: TextButton(
                            onPressed: state.cardsLoading
                                ? null
                                : () => context
                                      .read<CouponDetailCubit>()
                                      .loadMore(),
                            child: Text(
                              state.cardsLoading
                                  ? 'Cargando más...'
                                  : 'Ver más jugadores',
                            ),
                          ),
                        ),
                      );
                    }

                    final card = visibleCards[index];
                    return _RedeemedCardTile(
                      card: card,
                      coupon: widget.coupon,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.coupon, required this.onOpenDetail});

  final Coupon coupon;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.brandTealLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.brandTeal.withValues(alpha: 0.2),
              ),
            ),
            child: Icon(
              Icons.military_tech_rounded,
              color: AppColors.brandTeal,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Clientes que han redimido',
                        style: AppTypography.headlineSm.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.slate900,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.emerald50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.emerald200),
                      ),
                      child: Text(
                        '${coupon.redeemedCount} total',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.emerald800,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  coupon.name,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.slate600,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Ver detalle completo del cupón',
            icon: Icon(
              Icons.open_in_new_rounded,
              color: AppColors.brandTeal,
              size: 20,
            ),
            onPressed: onOpenDetail,
          ),
          IconButton(
            tooltip: 'Cerrar',
            icon: Icon(
              Icons.close_rounded,
              color: AppColors.slate500,
              size: 22,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _RedeemedCardTile extends StatelessWidget {
  const _RedeemedCardTile({required this.card, required this.coupon});

  final CouponCard card;
  final Coupon coupon;

  String _formatRedeemedDate(DateTime? dt) {
    if (dt == null) return 'Redimido';
    return 'Redimido el ${AppFormatters.mediumDate(dt)} ${AppFormatters.time(dt)}';
  }

  void _openWhatsApp(BuildContext context) {
    final text =
        '¡Hola ${card.customerName}! ⚽ Te contactamos de Mi Cancha para saber cómo fue tu experiencia al redimir tu beneficio de «${coupon.name}» (${coupon.rewardDescription}). ¡Esperamos verte pronto de nuevo!';
    final uri = ContactLauncher.whatsAppChat(card.customerPhone, text: text);
    if (uri != null) {
      ContactLauncher.open(uri);
    }
  }

  void _callPhone(BuildContext context) {
    final uri = ContactLauncher.dial(card.customerPhone);
    if (uri != null) {
      ContactLauncher.open(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials = card.customerName.trim().isNotEmpty
        ? card.customerName
              .trim()
              .split(' ')
              .map((e) => e.isNotEmpty ? e[0] : '')
              .take(2)
              .join()
              .toUpperCase()
        : 'C';

    final hasCourt = card.stamps.isNotEmpty &&
        card.stamps.last.courtNames.isNotEmpty;
    final courtName = hasCourt ? card.stamps.last.courtNames.first : null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.brandTeal.withValues(alpha: 0.15),
                child: Text(
                  initials,
                  style: AppTypography.labelMd.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.brandTeal,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.customerName,
                      style: AppTypography.labelLg.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.slate900,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ContactLauncher.display(card.customerPhone),
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.slate600,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.filledTonal(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.emerald50,
                      foregroundColor: AppColors.emerald800,
                      padding: const EdgeInsets.all(8),
                      minimumSize: const Size(36, 36),
                    ),
                    icon: const Icon(Icons.chat_rounded, size: 18),
                    tooltip: 'Escribir por WhatsApp',
                    onPressed: () => _openWhatsApp(context),
                  ),
                  const SizedBox(width: 6),
                  IconButton.outlined(
                    style: IconButton.styleFrom(
                      foregroundColor: AppColors.slate700,
                      side: BorderSide(color: AppColors.outlineVariant),
                      padding: const EdgeInsets.all(8),
                      minimumSize: const Size(36, 36),
                    ),
                    icon: const Icon(Icons.phone_outlined, size: 18),
                    tooltip: 'Llamar al cliente',
                    onPressed: () => _callPhone(context),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 15,
                      color: AppColors.emerald600,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _formatRedeemedDate(card.redeemedAt),
                      style: AppTypography.bodySm.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.slate800,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.card_giftcard_rounded,
                      size: 15,
                      color: AppColors.brandTeal,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      couponRewardTypeLabel(coupon),
                      style: AppTypography.bodySm.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brandTeal,
                      ),
                    ),
                  ],
                ),
                if (card.redeemedAmount != null && card.redeemedAmount! > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentLimeTint,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Descuento: ${AppFormatters.cop(card.redeemedAmount!)}',
                      style: AppTypography.labelSm.copyWith(
                        fontSize: 11,
                        color: AppColors.brandDark,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (courtName != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sports_soccer_rounded,
                        size: 14,
                        color: AppColors.slate500,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        courtName,
                        style: AppTypography.bodySm.copyWith(
                          fontSize: 12,
                          color: AppColors.slate600,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.hasSearchQuery,
    required this.couponName,
  });

  final bool hasSearchQuery;
  final String couponName;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.slate100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.card_giftcard_rounded,
                size: 32,
                color: AppColors.slate400,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              hasSearchQuery
                  ? 'No se encontraron clientes'
                  : 'Aún no hay clientes que hayan redimido',
              style: AppTypography.headlineSm.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.slate800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              hasSearchQuery
                  ? 'Prueba con otro término de búsqueda.'
                  : 'Cuando tus clientes completen sus sellos de $couponName y rediman su bono al momento del pago, aparecerán aquí con su historial.',
              style: AppTypography.bodySm.copyWith(
                color: AppColors.slate600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
