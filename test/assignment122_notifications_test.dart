import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:ronditrack_mobile/app/provider_retry.dart';
import 'package:ronditrack_mobile/app/ronditrack_app.dart';
import 'package:ronditrack_mobile/app/router.dart';
import 'package:ronditrack_mobile/core/money.dart';
import 'package:ronditrack_mobile/core/offline_mode.dart';
import 'package:ronditrack_mobile/core/push.dart';
import 'package:ronditrack_mobile/features/contributions/contribution_providers.dart';
import 'package:ronditrack_mobile/features/contributions/domain/payment_intent.dart';
import 'package:ronditrack_mobile/features/session/domain/persona.dart';
import 'package:ronditrack_mobile/features/session/presentation/auth_provider.dart';
import 'package:ronditrack_mobile/l10n/language_preference.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _data = {'type': 'cycle_update', 'stokvelId': '1', 'cycleId': '101'};

void main() {
  for (final persona in [Persona.demo, null, Persona.newcomer]) {
    testWidgets('cold notification launch for $persona', (tester) async {
      final route = pushRoute(_data)!;
      final container = ProviderContainer(
        retry: appRetry,
        overrides: [initialPushRouteProvider.overrideWithValue(route)],
      );
      addTearDown(container.dispose);
      if (persona != null) {
        await container.read(authProvider.notifier).signIn(persona.email);
      }
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RondiTrackApp(),
        ),
      );
      final router = container.read(routerProvider);
      expect(router.routeInformationProvider.value.uri.path, isNot('/home'));
      if (persona == null) {
        expect(
          router.routeInformationProvider.value.uri.queryParameters['from'],
          route,
        );
        await container.read(authProvider.notifier).signIn(Persona.demo.email);
      }
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, route);
      if (persona == Persona.newcomer) {
        expect(find.text('Cycle not found.'), findsOneWidget);
        expect(find.text('Contributions'), findsNothing);
      } else {
        expect(find.text('Cycle not found.'), findsNothing);
        expect(find.textContaining('Community'), findsWidgets);
      }
    });
  }

  for (final enabled in [true, false]) {
    testWidgets('permission prompt waits for payment, push enabled=$enabled', (
      tester,
    ) async {
      final platform = _FakePush();
      final prefs = _Preferences();
      var answered = false;
      when(() => prefs.getString(any())).thenAnswer((_) async => null);
      when(() => prefs.getBool(any())).thenAnswer((_) async => answered);
      when(() => prefs.setBool(any(), true)).thenAnswer((_) async {
        answered = true;
      });
      final notices = StreamController<PaymentNotice>.broadcast();
      addTearDown(notices.close);
      addTearDown(platform.ids.close);
      final container = ProviderContainer(
        retry: appRetry,
        overrides: [
          pushPlatformProvider.overrideWithValue(enabled ? platform : null),
          languagePreferencesProvider.overrideWithValue(prefs),
          offlineStorageEnabledProvider.overrideWithValue(true),
          initialPushRouteProvider.overrideWithValue('/profile'),
          paymentNoticeProvider.overrideWith((_) => notices.stream),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authProvider.notifier).signIn(Persona.demo.email);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const RondiTrackApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Payment updates'), findsNothing);
      void pay(String key) => notices.add((
        payment: PaymentIntent(
          key: key,
          target: (stokvelId: 1, cycleId: 101, userId: 1),
          amount: const Cents(45000),
          createdAt: DateTime.utc(2026),
        ),
        disposition: PaymentDisposition.paid,
        failure: null,
      ));

      pay('first');
      await tester.pumpAndSettle();
      if (enabled) {
        expect(find.text('Payment updates'), findsOneWidget);
        expect(platform.permissionRequests, 0);
        await tester.tap(find.text('Not now'));
        await tester.pumpAndSettle();
        expect(answered, isTrue);
      } else {
        expect(answered, isFalse);
        expect(find.text('Payment updates'), findsNothing);
      }
      pay('second');
      await tester.pumpAndSettle();
      expect(find.text('Payment updates'), findsNothing);
      expect(platform.permissionRequests, 0);
    });
  }

  test(
    'registration resends a new ID and signs out after API removal',
    () async {
      final platform = _FakePush();
      addTearDown(platform.ids.close);
      final events = <String>[];
      final registration = PushRegistration(
        platform,
        register: (id) async => events.add('registered $id'),
        unregister: (id) async => events.add('removed $id'),
      );
      addTearDown(registration.signOut);
      registration.signIn();
      platform.ids.add('first');
      await Future<void>.delayed(Duration.zero);
      platform.ids.add('replacement');
      await Future<void>.delayed(Duration.zero);
      await registration.signOut();
      events.add('signed out');
      expect(events, [
        'registered first',
        'registered replacement',
        'removed replacement',
        'signed out',
      ]);
    },
  );

  test('offline API and Firebase failures still allow sign-out', () async {
    final platform = _FakePush(fail: true);
    addTearDown(platform.ids.close);
    final registration = PushRegistration(
      platform,
      register: (_) async => throw StateError('Offline'),
      unregister: (_) async => throw StateError('Offline'),
    )..signIn();
    addTearDown(registration.signOut);
    platform.ids.add('offline');
    await Future<void>.delayed(Duration.zero);
    await registration.signOut();
  });
}

class _Preferences extends Mock implements SharedPreferencesAsync {}

class _FakePush implements PushPlatform {
  new({this.fail = false});

  final bool fail;
  int permissionRequests = 0;
  final ids = StreamController<String>.broadcast();

  @override
  Stream<String> get installations => ids.stream;
  @override
  Stream<Map<String, Object?>> get taps => const Stream.empty();
  @override
  Stream<Map<String, Object?>> get foreground => const Stream.empty();
  @override
  Future<Map<String, Object?>?> initialTap() async => null;
  @override
  Future<void> register() async {
    if (fail) throw StateError('Offline');
  }

  @override
  Future<void> unregister() async {}
  @override
  Future<void> requestPermission() async => permissionRequests++;
  @override
  Future<void> clear() async {}
  @override
  Future<void> show(String route) async {}
}
