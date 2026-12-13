import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_account/domain/entities/business_account.dart';
import 'package:mi_cancha/features/business_account/domain/entities/subscription_notice.dart';
import 'package:mi_cancha/features/business_account/presentation/state/subscription_notice_holder.dart';
import 'package:mi_cancha/features/business_account/presentation/utils/plan_upgrade_whatsapp.dart';
import 'package:mi_cancha/features/business_account/presentation/widgets/subscription_notice_widgets.dart';

Subscription _plan({
  int price = 117000,
  int? daysLeft,
  bool inGrace = false,
  bool expired = false,
  bool autoBilling = false,
  int? trialDaysLeft,
  bool trialExpired = false,
  DateTime? graceEndsAt,
}) => Subscription(
  planName: price == 0 ? 'Prueba' : 'Mi Cancha',
  monthlyPrice: price,
  since: DateTime(2026, 11, 1),
  nextPayment: DateTime(2026, 12, 15),
  courtLimit: 2,
  courtsInUse: 1,
  benefits: const [],
  autoBilling: autoBilling,
  planDaysLeft: daysLeft,
  inGrace: inGrace,
  planExpired: expired,
  graceEndsAt: graceEndsAt,
  trialDaysLeft: trialDaysLeft,
  trialExpired: trialExpired,
);

void main() {
  group('SubscriptionNotice.from', () {
    test('plan con tiempo de sobra: sin aviso', () {
      expect(SubscriptionNotice.from(_plan(daysLeft: 20)), isNull);
      expect(SubscriptionNotice.from(_plan(daysLeft: 4)), isNull);
    });

    test('plan que vence en 3 días o menos', () {
      final n = SubscriptionNotice.from(_plan(daysLeft: 3))!;
      expect(n.kind, SubscriptionNoticeKind.expiring);
      expect(n.daysLeft, 3);
      expect(n.urgent, isFalse);
      expect(SubscriptionNotice.from(_plan(daysLeft: 1))!.urgent, isTrue);
      expect(
        SubscriptionNotice.from(_plan(daysLeft: 0))!.title,
        'Tu plan vence hoy',
      );
    });

    test('con cobro automático no avisa que vence', () {
      expect(
        SubscriptionNotice.from(_plan(daysLeft: 1, autoBilling: true)),
        isNull,
      );
    });

    test('en gracia cuenta los días que quedan', () {
      final n = SubscriptionNotice.from(
        _plan(inGrace: true, graceEndsAt: DateTime(2026, 12, 18)),
        now: DateTime(2026, 12, 16, 9),
      )!;
      expect(n.kind, SubscriptionNoticeKind.grace);
      expect(n.daysLeft, 2);
      expect(n.urgent, isTrue);
    });

    test('pasada la gracia: cuenta en pausa', () {
      final n = SubscriptionNotice.from(_plan(expired: true))!;
      expect(n.kind, SubscriptionNoticeKind.paused);
      expect(n.isPaused, isTrue);
      expect(n.title, contains('pausa por falta de pago'));
    });

    test('prueba gratuita: avisa a 3 días y al terminar', () {
      expect(
        SubscriptionNotice.from(_plan(price: 0, trialDaysLeft: 10)),
        isNull,
      );
      final ending = SubscriptionNotice.from(
        _plan(price: 0, trialDaysLeft: 2),
      )!;
      expect(ending.kind, SubscriptionNoticeKind.trialEnding);
      expect(ending.isTrial, isTrue);
      expect(ending.renewLabel, 'Comprar un plan');
      final over = SubscriptionNotice.from(
        _plan(price: 0, trialExpired: true),
      )!;
      expect(over.kind, SubscriptionNoticeKind.trialPaused);
    });
  });

  group('aviso en pantalla', () {
    const notice = SubscriptionNotice(
      kind: SubscriptionNoticeKind.expiring,
      planName: 'Mi Cancha',
      daysLeft: 2,
    );

    Future<void> pump(
      WidgetTester tester, {
      required SubscriptionNoticeHolder holder,
      String? lastShown,
      List<String>? written,
    }) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: SubscriptionNoticeHost(
            holder: holder,
            readLastShown: () async => lastShown,
            writeLastShown: (day) async => written?.add(day),
            now: () => DateTime(2026, 12, 13),
            child: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    const Expanded(child: SizedBox()),
                    if (SubscriptionNoticeScope.noticeOf(context) case final n?)
                      SubscriptionNoticeBanner(notice: n),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('abre el diálogo una vez al día y deja la franja', (
      tester,
    ) async {
      final written = <String>[];
      final holder = SubscriptionNoticeHolder()..update(notice: notice);
      await pump(tester, holder: holder, written: written);

      expect(find.byKey(const Key('subscription-dialog')), findsOneWidget);
      expect(find.text('Tu plan vence en 2 días'), findsWidgets);
      expect(find.textContaining('3 días de gracia'), findsOneWidget);
      expect(
        find.text('No podrás crear reservas, cobros ni ventas.'),
        findsOneWidget,
      );
      expect(written, ['2026-12-13']);

      await tester.tap(find.byKey(const Key('subscription-dialog-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('subscription-dialog')), findsNothing);
      expect(find.byKey(const Key('subscription-banner')), findsOneWidget);
    });

    testWidgets('si ya se mostró hoy, solo queda la franja', (tester) async {
      final holder = SubscriptionNoticeHolder()..update(notice: notice);
      await pump(tester, holder: holder, lastShown: '2026-12-13');

      expect(find.byKey(const Key('subscription-dialog')), findsNothing);
      expect(find.byKey(const Key('subscription-banner')), findsOneWidget);

      await tester.tap(find.byKey(const Key('subscription-banner-detail')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('subscription-dialog')), findsOneWidget);
    });

    testWidgets('sin aviso no muestra nada', (tester) async {
      await pump(tester, holder: SubscriptionNoticeHolder());
      expect(find.byKey(const Key('subscription-dialog')), findsNothing);
      expect(find.byKey(const Key('subscription-banner')), findsNothing);
    });

    testWidgets('cuenta en pausa explica qué se detiene', (tester) async {
      final holder = SubscriptionNoticeHolder()
        ..update(
          notice: const SubscriptionNotice(
            kind: SubscriptionNoticeKind.paused,
            planName: 'Mi Cancha',
          ),
        );
      await pump(tester, holder: holder);
      expect(find.text('Mientras tu cuenta esté en pausa:'), findsOneWidget);
      expect(
        find.text('Solo podrás consultar tu información.'),
        findsOneWidget,
      );
    });
  });

  test('el WhatsApp de renovación lleva el plan y el negocio', () {
    final uri = renewalWhatsAppUri(
      planName: 'Mi Cancha',
      isTrial: false,
      businessName: 'Ultra Padel',
    );
    final text = Uri.decodeComponent(uri.toString().replaceAll('+', ' '));
    expect(text, contains('573208806654'));
    expect(text, contains('Ultra Padel'));
    expect(text, contains('renovar mi plan Mi Cancha'));
    final trial = Uri.decodeComponent(
      renewalWhatsAppUri(
        planName: 'Prueba',
        isTrial: true,
      ).toString().replaceAll('+', ' '),
    );
    expect(trial, contains('comprar un plan'));
  });

  test('el soporte abre el chat de +57 320 880 6654 con el mensaje escrito', () {
    final uri = supportWhatsAppUri(businessName: 'Ultra Padel');
    expect(uri.host, 'wa.me');
    expect(uri.path, '/573208806654');
    expect(
      uri.queryParameters['text'],
      'Hola, soy el administrador de Ultra Padel y necesito ayuda con Mi Cancha.',
    );
    expect(
      supportWhatsAppUri().queryParameters['text'],
      'Hola, necesito ayuda con Mi Cancha.',
    );
  });
}
