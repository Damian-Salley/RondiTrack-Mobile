import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:ronditrack_mobile/app/installed_version.dart';
import 'package:ronditrack_mobile/core/api_failure.dart';
import 'package:ronditrack_mobile/core/push.dart';
import 'package:ronditrack_mobile/features/contributions/contribution_providers.dart';
import 'package:ronditrack_mobile/features/contributions/data/proof_photo.dart';
import 'package:ronditrack_mobile/features/contributions/presentation/proof_upload_screen.dart';

void main() {
  test('push routes accept only the known type and plain positive IDs', () {
    const data = {'type': 'cycle_update', 'stokvelId': '17', 'cycleId': '42'};
    expect(pushRoute(data), '/stokvels/17/cycles/42');
    for (final value in [
      17,
      '0',
      '-1',
      '01',
      '2147483648',
      '3/4',
      '3?x=1',
      '3%2F4',
    ]) {
      expect(pushRoute({...data, 'stokvelId': value}), isNull);
      expect(pushRoute({...data, 'cycleId': value}), isNull);
    }
    expect(pushRoute({...data, 'type': 'other'}), isNull);
    expect(pushRoute({...data, 'amount': '45000'}), isNull);
  });

  test(
    'proof JPEG bakes rotation, resizes and removes embedded GPS EXIF',
    () async {
      final original = image.Image(width: 1800, height: 100);
      original.exif.imageIfd.orientation = 6;
      original.exif.gpsIfd.setGpsLocation(latitude: -26.2, longitude: 28.04);
      final input = image.encodeJpg(original);
      expect(image.decodeJpg(input)!.exif.gpsIfd.gpsLatitude, isNotNull);
      final result = await prepareProof(input);
      final decoded = image.decodeJpg(result)!;
      expect(decoded.height, 1600);
      expect(decoded.width, lessThan(decoded.height));
      expect(decoded.exif.isEmpty, isTrue);
      expect(result.length, lessThanOrEqualTo(5 * 1024 * 1024));
    },
  );

  testWidgets('proof upload disables both sources while the request runs', (
    tester,
  ) async {
    final pending = Completer<void>();
    final picker = _TestPicker();
    var uploads = 0;
    const target = (stokvelId: 1, cycleId: 42, userId: 7);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          proofPickerProvider.overrideWithValue(picker),
          prepareProofProvider.overrideWithValue((bytes) async => bytes),
          uploadProofProvider.overrideWithValue((payment, jpeg) async {
            expect(payment, target);
            expect(jpeg, [1, 2, 3]);
            uploads++;
            await pending.future;
          }),
        ],
        child: const MaterialApp(home: ProofUploadScreen(target: target)),
      ),
    );
    await tester.tap(find.text('Take a photo'));
    await tester.pump();
    expect(picker.usedCamera, isTrue);
    expect(find.text('Uploading proof…'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    expect(uploads, 1);
    pending.completeError(const OfflineFailure());
    await tester.pumpAndSettle();
    expect(find.text(const OfflineFailure().message), findsOneWidget);
  });

  test('installed version shows the build number and flavour', () {
    final package = PackageInfo(
      appName: 'RondiTrack Staging',
      packageName: 'za.co.damiansalley.ronditrack_mobile.staging',
      version: '1.4.0',
      buildNumber: '37',
    );
    expect(
      installedVersion(package, 'staging'),
      'Version 1.4.0 (37) · staging',
    );
    expect(sentryRelease(package), '${package.packageName}@1.4.0+37');
  });
}

class _TestPicker implements ProofPicker {
  bool usedCamera = false;

  @override
  Future<Uint8List?> pick({required bool camera}) async {
    usedCamera = camera;
    return Uint8List.fromList([1, 2, 3]);
  }
}
