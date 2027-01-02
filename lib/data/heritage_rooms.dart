/// The rooms of the four heritage atlases: thirty real places, from Historic
/// Cairo's mamluk hall to a Jazan thatched majlis and the Koutoubia garden,
/// each cut open from one corner the way the coach's own room is.
///
/// The pictures are cut out of the atlases by `tool/extract_heritage_atlases.py`
/// into `assets/heritage/`: the atlas's own paper dropped, the room trimmed to
/// itself, its floor corners read off it. `catalog.json` beside them says
/// which page each came from.
library;

import 'dart:ui';

import '../l10n/app_localizations.dart';

/// The four atlases the rooms come from.
enum HeritageAtlas {
  egypt('eg', 'مصر', 'Egypt'),
  levant('sh', 'بلاد الشام', 'The Levant'),
  morocco('ma', 'المغرب', 'Morocco'),
  saudi('sa', 'السعودية', 'Saudi Arabia');

  final String code, ar, en;
  const HeritageAtlas(this.code, this.ar, this.en);

  String name(AppLocalizations l10n) => l10n.isRtl ? ar : en;
}

/// One room of the atlases: its place and the picture of its room.
class HeritageRoom {
  /// Which atlas it came from, as [HeritageAtlas.code].
  final String atlas;

  /// Its file name in `assets/heritage/`, without the extension.
  final String id;

  /// Its name in Arabic, as the atlas titles the page, and a short reading
  /// of it in English.
  final String ar, en;

  /// The picture's own size in pixels, so it is measured the same on every
  /// screen.
  final double width, height;

  /// The room's floor as the three corners the reader can see: the front
  /// point its cut walls come to, and the two corners the cut edges run to —
  /// each a part of the picture's own width and height.
  final Offset near, left, right;

  const HeritageRoom(this.atlas, this.id, this.ar, this.en, this.width, this.height, this.near, this.left, this.right);

  String get asset => 'assets/heritage/$id.webp';

  String name(AppLocalizations l10n) => l10n.isRtl ? ar : en;

  /// Its atlas's name in the reader's tongue.
  String atlasName(AppLocalizations l10n) => HeritageAtlas.values.firstWhere((a) => a.code == atlas, orElse: () => HeritageAtlas.egypt).name(l10n);
}

const heritageRooms = [
  // أطلس البيوت التراثية في مصر — ثمانية أماكن
  HeritageRoom('eg', 'eg_cairo', 'القاهرة التاريخية', 'Historic Cairo', 800, 754, Offset(0.583, 0.985), Offset(0.163, 0.802), Offset(0.983, 0.726)),
  HeritageRoom('eg', 'eg_alexandria', 'الإسكندرية', 'Alexandria', 800, 735, Offset(0.498, 0.985), Offset(0.078, 0.780), Offset(0.917, 0.780)),
  HeritageRoom('eg', 'eg_portsaid', 'بورسعيد', 'Port Said', 800, 566, Offset(0.583, 0.984), Offset(0.181, 0.817), Offset(0.985, 0.713)),
  HeritageRoom('eg', 'eg_delta', 'الدلتا', 'The Delta', 800, 601, Offset(0.497, 0.985), Offset(0.079, 0.717), Offset(0.916, 0.714)),
  HeritageRoom('eg', 'eg_fayoum', 'الفيوم', 'Fayoum', 800, 583, Offset(0.347, 0.984), Offset(0.014, 0.753), Offset(0.751, 0.908)),
  HeritageRoom('eg', 'eg_siwa', 'واحة سيوة', 'Siwa', 800, 672, Offset(0.499, 0.984), Offset(0.080, 0.766), Offset(0.917, 0.760)),
  HeritageRoom('eg', 'eg_luxor', 'الأقصر', 'Luxor', 800, 638, Offset(0.495, 0.984), Offset(0.085, 0.850), Offset(0.863, 0.854)),
  HeritageRoom('eg', 'eg_nubia', 'النوبة', 'Nubia', 800, 716, Offset(0.502, 0.985), Offset(0.083, 0.776), Offset(0.920, 0.771)),
  // أطلس العمارة التراثية في بلاد الشام — خمسة أماكن
  HeritageRoom('sh', 'sh_damascus', 'دمشق', 'Damascus', 800, 607, Offset(0.371, 0.985), Offset(0.013, 0.686), Offset(0.749, 0.889)),
  HeritageRoom('sh', 'sh_aleppo', 'حلب', 'Aleppo', 800, 478, Offset(0.350, 0.984), Offset(0.142, 0.790), Offset(0.770, 0.931)),
  HeritageRoom('sh', 'sh_jerusalem', 'القدس', 'Jerusalem', 800, 546, Offset(0.427, 0.985), Offset(0.054, 0.834), Offset(0.748, 0.977)),
  HeritageRoom('sh', 'sh_lebanon', 'جبل لبنان', 'Mount Lebanon', 800, 619, Offset(0.463, 0.985), Offset(0.046, 0.770), Offset(0.882, 0.782)),
  HeritageRoom('sh', 'sh_salt', 'السلط', 'As-Salt', 800, 583, Offset(0.489, 0.984), Offset(0.069, 0.728), Offset(0.908, 0.726)),
  // أطلس العمارة التراثية في المغرب — سبعة أماكن
  HeritageRoom('ma', 'ma_marrakech', 'مراكش', 'Marrakech', 800, 440, Offset(0.129, 0.984), Offset(0.009, 0.738), Offset(0.548, 0.811)),
  HeritageRoom('ma', 'ma_koutoubia', 'جامع الكتبية', 'Koutoubia', 800, 430, Offset(0.077, 0.984), Offset(0.019, 0.894), Offset(0.462, 0.900)),
  HeritageRoom('ma', 'ma_fes', 'فاس', 'Fez', 800, 574, Offset(0.308, 0.984), Offset(0.037, 0.812), Offset(0.661, 0.821)),
  HeritageRoom('ma', 'ma_chefchaouen', 'شفشاون', 'Chefchaouen', 800, 393, Offset(0.446, 0.982), Offset(0.060, 0.806), Offset(0.767, 0.722)),
  HeritageRoom('ma', 'ma_rabat', 'الرباط', 'Rabat', 800, 496, Offset(0.336, 0.984), Offset(0.011, 0.727), Offset(0.747, 0.870)),
  HeritageRoom('ma', 'ma_essaouira', 'الصويرة', 'Essaouira', 800, 529, Offset(0.555, 0.984), Offset(0.135, 0.721), Offset(0.974, 0.693)),
  HeritageRoom('ma', 'ma_aitbenhaddou', 'آيت بن حدو', 'Aït Ben Haddou', 800, 544, Offset(0.321, 0.984), Offset(0.018, 0.691), Offset(0.704, 0.920)),
  // أطلس الديرة في السعودية — عشرة أماكن
  HeritageRoom('sa', 'sa_makkah', 'مكة المكرمة', 'Makkah', 800, 708, Offset(0.498, 0.985), Offset(0.079, 0.777), Offset(0.917, 0.782)),
  HeritageRoom('sa', 'sa_madinah', 'المدينة المنورة', 'Madinah', 800, 738, Offset(0.502, 0.985), Offset(0.083, 0.781), Offset(0.921, 0.762)),
  HeritageRoom('sa', 'sa_najd', 'نجد', 'Najd', 800, 654, Offset(0.500, 0.984), Offset(0.081, 0.767), Offset(0.919, 0.762)),
  HeritageRoom('sa', 'sa_asir', 'عسير', 'Asir', 800, 678, Offset(0.502, 0.983), Offset(0.083, 0.778), Offset(0.922, 0.769)),
  HeritageRoom('sa', 'sa_hijaz', 'الحجاز', 'Hijaz', 800, 716, Offset(0.355, 0.985), Offset(0.020, 0.724), Offset(0.774, 0.817)),
  HeritageRoom('sa', 'sa_jazan', 'جازان', 'Jazan', 800, 667, Offset(0.538, 0.985), Offset(0.165, 0.919), Offset(0.880, 0.895)),
  HeritageRoom('sa', 'sa_ula', 'العلا', 'AlUla', 800, 673, Offset(0.498, 0.984), Offset(0.079, 0.770), Offset(0.917, 0.769)),
  HeritageRoom('sa', 'sa_baha', 'الباحة', 'Al Bahah', 800, 576, Offset(0.496, 0.984), Offset(0.076, 0.739), Offset(0.915, 0.741)),
  HeritageRoom('sa', 'sa_hail', 'حائل', 'Hail', 800, 613, Offset(0.485, 0.984), Offset(0.066, 0.710), Offset(0.904, 0.705)),
  HeritageRoom('sa', 'sa_ahsa', 'الأحساء', 'Al-Ahsa', 800, 628, Offset(0.468, 0.984), Offset(0.049, 0.738), Offset(0.888, 0.757)),
];

/// The room of an atlas place by its id, or null when it isn't one.
HeritageRoom? heritageRoom(String id) {
  for (final r in heritageRooms) {
    if (r.id == id) return r;
  }
  return null;
}

/// The rooms of one atlas, in its own order.
List<HeritageRoom> heritageOf(HeritageAtlas atlas) => [for (final r in heritageRooms) if (r.atlas == atlas.code) r];
