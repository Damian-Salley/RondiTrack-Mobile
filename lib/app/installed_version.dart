import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

final installedPackageProvider = FutureProvider<PackageInfo?>((_) => null);

String installedVersion(PackageInfo info, String flavor) =>
    'Version ${info.version} (${info.buildNumber}) · $flavor';

String sentryRelease(PackageInfo info) =>
    '${info.packageName}@${info.version}+${info.buildNumber}';
