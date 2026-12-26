import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/health_source.dart';
import '../services/platform_health_source.dart';

/// The one place the UI gets a [HealthSource] from, so tests (and a future
/// fake/demo source) override a single provider instead of touching widgets.
final healthSourceProvider = Provider<HealthSource>(
  (ref) => const MethodChannelHealthSource(),
);
