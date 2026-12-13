import 'package:flutter/widgets.dart';

import '../../domain/entities/subscription_notice.dart';

/// Aviso de cobro vigente del negocio (lo actualiza el panel al cargar la
/// cuenta) y el nombre del negocio para escribir a Mi Cancha.
class SubscriptionNoticeHolder extends ChangeNotifier {
  SubscriptionNotice? _notice;
  String? _businessName;

  SubscriptionNotice? get notice => _notice;
  String? get businessName => _businessName;

  void update({SubscriptionNotice? notice, String? businessName}) {
    if (_notice == notice && _businessName == businessName) return;
    _notice = notice;
    _businessName = businessName;
    notifyListeners();
  }
}

/// Expone el [SubscriptionNoticeHolder] al árbol.
class SubscriptionNoticeScope
    extends InheritedNotifier<SubscriptionNoticeHolder> {
  const SubscriptionNoticeScope({
    super.key,
    required SubscriptionNoticeHolder super.notifier,
    required super.child,
  });

  /// `null` si no hay aviso (o no hay [SubscriptionNoticeScope], p. ej. en
  /// tests).
  static SubscriptionNotice? noticeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<SubscriptionNoticeScope>()
      ?.notifier
      ?.notice;

  static String? businessNameOf(BuildContext context) => context
      .getInheritedWidgetOfExactType<SubscriptionNoticeScope>()
      ?.notifier
      ?.businessName;
}
