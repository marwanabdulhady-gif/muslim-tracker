import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/house.dart';
import '../widgets/illustrations/room.dart' show Mosque;

/// Who you sit with in the mosque: the family round its khatma, or those
/// reading the same page anywhere, or people who pray in my own mosque.
enum MosqueCircle { family, world, mine }

final mosqueCircleProvider = StateProvider<MosqueCircle>((ref) => MosqueCircle.family);

/// The mosque the circles sit in: the one last picked.
final mosqueProvider = Provider<Mosque>((ref) => Mosque.values.asNameMap()[ref.watch(houseProvider.select((h) => h.mosque))] ?? Mosque.azhar);

/// Which of my mosque's sittings is in front.
final mosqueSittingProvider = StateProvider<int>((ref) => 0);
