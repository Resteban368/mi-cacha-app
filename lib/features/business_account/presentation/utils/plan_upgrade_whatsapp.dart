import 'package:flutter/material.dart';

import '../../../../core/utils/contact_launcher.dart';

/// WhatsApp de ventas de Mi Cancha: ahí se pide el cambio de plan.
const planSalesWhatsApp = '+573208806654';

/// Chat con ventas con el pedido ya escrito.
Uri planUpgradeWhatsAppUri(String nextPlan, {String? businessName}) {
  final name = businessName?.trim();
  final text = name == null || name.isEmpty
      ? 'Hola, quiero cambiar mi negocio al plan $nextPlan.'
      : 'Hola, soy el administrador de $name y quiero cambiar al plan '
            '$nextPlan.';
  return ContactLauncher.whatsAppChat(planSalesWhatsApp, text: text)!;
}

/// Chat con ventas pidiendo más canchas de las [courtLimit] contratadas.
Uri moreCourtsWhatsAppUri(int courtLimit, {String? businessName}) {
  final name = businessName?.trim();
  final courts = courtLimit == 1
      ? '1 cancha contratada'
      : '$courtLimit canchas contratadas';
  final text = name == null || name.isEmpty
      ? 'Hola, quiero ampliar mi plan: hoy tengo $courts y necesito más.'
      : 'Hola, soy el administrador de $name y quiero ampliar mi plan: hoy '
            'tengo $courts y necesito más.';
  return ContactLauncher.whatsAppChat(planSalesWhatsApp, text: text)!;
}

/// Chat con ventas pidiendo activar el módulo de Ventas e inventario.
Uri salesModuleRequestWhatsAppUri({String? businessName}) {
  final name = businessName?.trim();
  final text = name == null || name.isEmpty
      ? 'Hola, quiero activar el módulo de Ventas e inventario para mi '
            'negocio.'
      : 'Hola, soy el administrador de $name y quiero activar el módulo de '
            'Ventas e inventario.';
  return ContactLauncher.whatsAppChat(planSalesWhatsApp, text: text)!;
}

/// Abre el chat de cambio de plan; si no se puede, lo avisa.
Future<void> openPlanUpgrade(
  BuildContext context,
  String nextPlan, {
  String? businessName,
  UrlOpener? opener,
}) => _openSalesChat(
  context,
  planUpgradeWhatsAppUri(nextPlan, businessName: businessName),
  opener,
);

/// Abre el chat para pedir más canchas.
Future<void> openMoreCourtsRequest(
  BuildContext context,
  int courtLimit, {
  String? businessName,
  UrlOpener? opener,
}) => _openSalesChat(
  context,
  moreCourtsWhatsAppUri(courtLimit, businessName: businessName),
  opener,
);

/// Abre el chat para pedir el módulo de Ventas e inventario.
Future<void> openSalesModuleRequest(
  BuildContext context, {
  String? businessName,
  UrlOpener? opener,
}) => _openSalesChat(
  context,
  salesModuleRequestWhatsAppUri(businessName: businessName),
  opener,
);

/// Chat con soporte de Mi Cancha para pedir ayuda.
Uri supportWhatsAppUri({String? businessName}) {
  final name = businessName?.trim();
  final text = name == null || name.isEmpty
      ? 'Hola, necesito ayuda con Mi Cancha.'
      : 'Hola, soy el administrador de $name y necesito ayuda con Mi Cancha.';
  return ContactLauncher.whatsAppChat(planSalesWhatsApp, text: text)!;
}

/// Abre el chat de soporte por WhatsApp.
Future<void> openSupportChat(
  BuildContext context, {
  String? businessName,
  UrlOpener? opener,
}) => _openSalesChat(
  context,
  supportWhatsAppUri(businessName: businessName),
  opener,
);

/// Chat con ventas para renovar o pagar la suscripción.
Uri renewalWhatsAppUri({
  required String planName,
  required bool isTrial,
  String? businessName,
}) {
  final name = businessName?.trim();
  final who = name == null || name.isEmpty
      ? 'Hola, soy el administrador de mi negocio'
      : 'Hola, soy el administrador de $name';
  final text = isTrial
      ? '$who y quiero comprar un plan para seguir usando Mi Cancha.'
      : '$who y quiero renovar mi plan $planName.';
  return ContactLauncher.whatsAppChat(planSalesWhatsApp, text: text)!;
}

/// Abre el chat para renovar la suscripción.
Future<void> openRenewalRequest(
  BuildContext context, {
  required String planName,
  required bool isTrial,
  String? businessName,
  UrlOpener? opener,
}) => _openSalesChat(
  context,
  renewalWhatsAppUri(
    planName: planName,
    isTrial: isTrial,
    businessName: businessName,
  ),
  opener,
);

/// Abre el chat con ventas; si no se puede, deja el número a la vista.
Future<void> _openSalesChat(
  BuildContext context,
  Uri uri,
  UrlOpener? opener,
) async {
  final opened = opener == null
      ? await ContactLauncher.open(uri)
      : await ContactLauncher.open(uri, opener: opener);
  if (opened || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        content: Text(
          'No pudimos abrir WhatsApp. Escríbenos al +57 320 880 6654.',
        ),
      ),
    );
}
