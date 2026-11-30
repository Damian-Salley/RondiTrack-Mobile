import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ronditrack_mobile/app/app_theme.dart';
import 'package:ronditrack_mobile/app/router.dart';
import 'package:ronditrack_mobile/core/offline_mode.dart';
import 'package:ronditrack_mobile/core/push.dart';
import 'package:ronditrack_mobile/features/contributions/contribution_providers.dart';
import 'package:ronditrack_mobile/features/contributions/domain/payment_intent.dart';
import 'package:ronditrack_mobile/features/contributions/presentation/payment_notice_text.dart';
import 'package:ronditrack_mobile/features/session/presentation/auth_provider.dart';
import 'package:ronditrack_mobile/features/stokvels/stokvel_providers.dart';
import 'package:ronditrack_mobile/l10n/language_preference.dart';
import 'package:ronditrack_mobile/l10n/localization.dart';

// Defines the main application and its appearance.
class RondiTrackApp extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<RondiTrackApp> createState() => _RondiTrackAppState();
}

class _RondiTrackAppState extends ConsumerState<RondiTrackApp> {
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<Map<String, Object?>>? _tapSubscription;
  StreamSubscription<Map<String, Object?>>? _foregroundSubscription;
  bool _prompting = false;
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _syncPayments);
    final platform = ref.read(pushPlatformProvider);
    if (platform == null) return;
    _tapSubscription = platform.taps.listen((data) {
      final route = pushRoute(data);
      if (mounted && route != null) ref.read(routerProvider).go(route);
    }, onError: (Object _) {});
    _foregroundSubscription = platform.foreground.listen((data) {
      if (!mounted || ref.read(authProvider) is! SignedIn) return;
      final route = pushRoute(data);
      if (route == null) return;
      final parts = route.split('/');
      final cycle = cycleDetailProvider(
        int.parse(parts[2]),
        int.parse(parts[4]),
      );
      unawaited(bestEffortPush(() => ref.refresh(cycle.future)));
      unawaited(bestEffortPush(() => platform.show(route)));
    }, onError: (Object _) {});
  }

  Future<void> _askForPush() async {
    final platform = ref.read(pushPlatformProvider);
    final preferences = ref.read(languagePreferencesProvider);
    if (platform == null || preferences == null || _prompting) return;
    _prompting = true;
    try {
      const key = 'notification_prompt_answered';
      if (await preferences.getBool(key) ?? false) return;
      final context = _messenger.currentState?.context;
      final navigator = ref
          .read(routerProvider)
          .routerDelegate
          .navigatorKey
          .currentContext;
      if (!mounted || context == null || navigator == null) return;
      await preferences.setBool(key, true);
      if (!navigator.mounted ||
          !mounted ||
          ref.read(authProvider) is! SignedIn) {
        return;
      }
      final accepted = await showDialog<bool>(
        context: navigator,
        builder: (context) => AlertDialog(
          title: const Text('Payment updates'),
          content: const Text(
            'Would you like RondiTrack to let you know when the '
            'treasurer confirms a payment?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes'),
            ),
          ],
        ),
      );
      if (accepted ?? false) await bestEffortPush(platform.requestPermission);
    } on Object {
      // The recorded payment stays successful if settings or Android fail.
    } finally {
      _prompting = false;
    }
  }

  void _syncPayments() {
    if (ref.read(offlineStorageEnabledProvider) &&
        ref.read(authProvider) is SignedIn) {
      unawaited(ref.read(paymentOutboxSyncProvider).flush());
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_tapSubscription?.cancel());
    unawaited(_foregroundSubscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(offlineStorageEnabledProvider)) {
      ref.listen(paymentNoticeProvider, (_, next) {
        final mountedContext = _messenger.currentContext;
        final notice = next.asData?.value;
        if (notice?.disposition == PaymentDisposition.paid) {
          unawaited(_askForPush());
        }
        if (notice == null || mountedContext == null) return;
        _messenger.currentState?.showSnackBar(
          SnackBar(
            content: Text(paymentNoticeText(mountedContext.strings, notice)),
          ),
        );
      });
    }
    ref.listen(authProvider, (previous, next) {
      if (next is SignedIn && previous is! SignedIn) _syncPayments();
      if (next is SignedOut && previous is SignedIn) {
        _messenger.currentState?.clearSnackBars();
        ref.invalidate(paymentNoticeProvider);
      }
    });
    return MaterialApp.router(
      onGenerateTitle: (context) => context.strings.appName,
      scaffoldMessengerKey: _messenger,
      locale: ref.watch(languageProvider).value,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: rondiTheme(Brightness.light),
      darkTheme: rondiTheme(Brightness.dark),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
