import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract interface class PushPlatform {
  Stream<String> get installations;
  Stream<Map<String, Object?>> get taps;
  Stream<Map<String, Object?>> get foreground;
  Future<Map<String, Object?>?> initialTap();
  Future<void> register();
  Future<void> unregister();
  Future<void> show(String route);
  Future<void> requestPermission();
  Future<void> clear();
}

final pushPlatformProvider = Provider<PushPlatform?>((_) => null);
final initialPushRouteProvider = Provider<String?>((_) => null);
final beforeSignOutProvider = Provider<Future<void> Function()?>((_) => null);

String? pushRoute(Map<String, Object?> data) {
  final stokvel = data['stokvelId'];
  final cycle = data['cycleId'];
  if (data['type'] != 'cycle_update' ||
      data.length != 3 ||
      !_plainId(stokvel) ||
      !_plainId(cycle)) {
    return null;
  }
  return '/stokvels/$stokvel/cycles/$cycle';
}

bool _plainId(Object? value) {
  if (value is! String || !RegExp(r'^[1-9][0-9]{0,9}$').hasMatch(value)) {
    return false;
  }
  final id = int.tryParse(value);
  return id != null && id <= 2147483647 && id.toString() == value;
}

Future<T?> bestEffortPush<T>(Future<T> Function() operation) async {
  try {
    return await operation().timeout(const Duration(seconds: 3));
  } on Object {
    return null;
  }
}

/// Serialize changes so a pending registration finishes before its DELETE.
class PushRegistration {
  new(this.platform, {required this.register, required this.unregister});

  final PushPlatform platform;
  final Future<void> Function(String) register;
  final Future<void> Function(String) unregister;
  StreamSubscription<String>? _subscription;
  Timer? _retry;
  Future<void> _pending = Future.value();
  String? _id;
  bool _active = false;
  int _epoch = 0;

  void signIn() {
    if (_active) return;
    _active = true;
    _epoch++;
    _subscription = platform.installations.listen((id) {
      if (!_active) return;
      _id = id;
      _send();
    }, onError: (Object _) {});
    unawaited(bestEffortPush(platform.register));
    // Retry if an offline launch could not reach the registration endpoint.
    _retry = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_id == null) {
        unawaited(bestEffortPush(platform.register));
      } else {
        _send();
      }
    });
  }

  String? _sent;

  void _send() {
    final epoch = _epoch;
    final id = _id;
    _pending = _pending.then((_) async {
      if (!_active ||
          epoch != _epoch ||
          id == null ||
          id == _sent ||
          id != _id) {
        return;
      }
      final sent = await bestEffortPush(() async {
        await register(id);
        return true;
      });
      if (epoch == _epoch && (sent ?? false)) _sent = id;
    });
  }

  Future<void> signOut() async {
    if (!_active) return;
    _active = false;
    _epoch++;
    _retry?.cancel();
    final id = _id;
    _id = null;
    _sent = null;
    unawaited(bestEffortPush(platform.clear));
    unawaited(bestEffortPush(platform.unregister));
    await _subscription?.cancel();
    await bestEffortPush(() async {
      await _pending.timeout(const Duration(seconds: 1), onTimeout: () {});
      if (id != null) await unregister(id);
    });
  }
}
