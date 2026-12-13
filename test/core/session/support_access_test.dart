import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mi_cancha/core/router/app_routes.dart';
import 'package:mi_cancha/core/session/session.dart';
import 'package:mi_cancha/core/session/session_manager.dart';
import 'package:mi_cancha/core/session/session_storage.dart';
import 'package:mi_cancha/core/session/support_access.dart';
import 'package:mi_cancha/core/widgets/support_access_banner.dart';
import 'package:mi_cancha/features/auth/presentation/pages/support_access_page.dart';

String _jwt(Map<String, Object?> payload) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'RS256'})}.${part(payload)}.firma';
}

int _in(Duration d) => DateTime.now().add(d).millisecondsSinceEpoch ~/ 1000;

class _MemoryStorage implements SessionStorage {
  Session? saved;

  @override
  Future<Session?> read() async => saved;

  @override
  Future<void> write(Session session) async => saved = session;

  @override
  Future<void> clear() async => saved = null;
}

void main() {
  group('SupportAccess.fromToken', () {
    test('reconoce el token de soporte y su vencimiento', () {
      final access = SupportAccess.fromToken(
        _jwt({'sub': 'neg', 'imp': 'adm-1', 'exp': 1800000000}),
      );
      expect(access?.adminId, 'adm-1');
      expect(
        access?.expiresAt,
        DateTime.fromMillisecondsSinceEpoch(1800000000 * 1000),
      );
    });

    test('una sesión normal o un token ilegible no son de soporte', () {
      expect(
        SupportAccess.fromToken(_jwt({'sub': 'neg', 'exp': 1800000000})),
        isNull,
      );
      expect(SupportAccess.fromToken('no-es-un-jwt'), isNull);
      expect(SupportAccess.fromToken('a.%%%.c'), isNull);
      expect(SupportAccess.fromToken(null), isNull);
    });
  });

  group('SupportAccessBanner', () {
    Future<SessionManager> pump(WidgetTester tester, String? token) async {
      final session = SessionManager(_MemoryStorage());
      if (token != null) {
        await session.start(
          Session(
            accessToken: token,
            role: Session.businessAdminRole,
            displayName: 'Canchas El Golazo',
          ),
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          home: SupportAccessBanner(
            session: session,
            child: const Scaffold(body: Text('panel')),
          ),
        ),
      );
      return session;
    }

    testWidgets('con acceso de soporte avisa y deja salir', (tester) async {
      final session = await pump(
        tester,
        _jwt({'imp': 'adm-1', 'exp': _in(const Duration(minutes: 30))}),
      );

      expect(find.byKey(const Key('support-banner-text')), findsOneWidget);
      expect(find.textContaining('Canchas El Golazo'), findsOneWidget);
      expect(find.text('panel'), findsOneWidget);

      await tester.tap(find.byKey(const Key('support-banner-exit')));
      await tester.pump();

      expect(session.current, isNull);
      expect(find.byKey(const Key('support-banner-text')), findsNothing);
    });

    testWidgets('con una sesión normal no muestra nada', (tester) async {
      await pump(tester, _jwt({'exp': _in(const Duration(minutes: 30))}));

      expect(find.byKey(const Key('support-banner-text')), findsNothing);
      expect(find.text('panel'), findsOneWidget);
    });
  });

  group('SupportAccessPage', () {
    Future<(SessionManager, GoRouter)> open(
      WidgetTester tester,
      String? token,
    ) async {
      final session = SessionManager(_MemoryStorage());
      final router = GoRouter(
        initialLocation: AppRoutes.businessSupport,
        routes: [
          GoRoute(
            path: AppRoutes.businessSupport,
            builder: (_, _) => SupportAccessPage(
              session: session,
              token: token,
              name: 'Camilo',
            ),
          ),
          GoRoute(
            path: AppRoutes.businessReservations,
            builder: (_, _) => const Text('reservas'),
          ),
          GoRoute(
            path: AppRoutes.businessLogin,
            builder: (_, _) => const Text('login'),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      return (session, router);
    }

    testWidgets('abre la sesión sin refresh token y va a las reservas', (
      tester,
    ) async {
      final token = _jwt({
        'imp': 'adm-1',
        'exp': _in(const Duration(minutes: 30)),
      });
      final (session, _) = await open(tester, token);

      expect(find.text('reservas'), findsOneWidget);
      expect(session.accessToken, token);
      expect(session.refreshToken, isNull);
      expect(session.isBusinessAdmin, isTrue);
      expect(session.current?.displayName, 'Camilo');
    });

    testWidgets('un enlace vencido, sin token o de sesión normal va al login', (
      tester,
    ) async {
      for (final token in [
        _jwt({'imp': 'adm-1', 'exp': _in(const Duration(minutes: -1))}),
        _jwt({'exp': _in(const Duration(minutes: 30))}),
        null,
      ]) {
        final (session, _) = await open(tester, token);
        expect(find.text('login'), findsOneWidget);
        expect(session.current, isNull);
      }
    });
  });
}
