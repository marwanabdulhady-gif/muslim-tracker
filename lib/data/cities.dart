import 'package:adhan/adhan.dart';

/// A city the user can pick for prayer times (calculated offline).
class City {
  final String id;
  final String ar;
  final String en;
  final double lat;
  final double lng;
  final CalculationMethod method;

  const City(this.id, this.ar, this.en, this.lat, this.lng, this.method);

  String name(String lang) => lang == 'ar' ? ar : en;

  bool get isCustom => id == customCityId;

  /// The user's own GPS location; the calculation method is picked by region.
  factory City.custom(double lat, double lng) =>
      City(customCityId, 'موقعي الحالي', 'My location', lat, lng, methodFor(lat, lng));
}

const customCityId = 'custom';

/// Rough regional choice of calculation method for a GPS position.
CalculationMethod methodFor(double lat, double lng) {
  bool box(double la1, double la2, double lo1, double lo2) => lat >= la1 && lat <= la2 && lng >= lo1 && lng <= lo2;
  if (box(22, 31.7, 24.7, 34.9)) return CalculationMethod.egyptian;
  if (box(24.4, 26.3, 50.7, 51.7)) return CalculationMethod.qatar;
  if (box(22.5, 26.3, 51.7, 56.5)) return CalculationMethod.dubai;
  if (box(28.5, 30.2, 46.5, 48.5)) return CalculationMethod.kuwait;
  if (box(16, 32.5, 34.5, 55.7)) return CalculationMethod.umm_al_qura;
  // Maghreb (Morocco / Algeria / Tunisia / Libya) — MWL is the common default.
  if (box(19.5, 37.6, -13.5, 25.0)) return CalculationMethod.muslim_world_league;
  return CalculationMethod.muslim_world_league;
}

const cities = <City>[
  // Saudi Arabia — Umm al-Qura
  City('makkah', 'مكة المكرمة', 'Makkah', 21.4225, 39.8262, CalculationMethod.umm_al_qura),
  City('jeddah', 'جدة', 'Jeddah', 21.5433, 39.1728, CalculationMethod.umm_al_qura),
  City('madinah', 'المدينة المنورة', 'Madinah', 24.4672, 39.6111, CalculationMethod.umm_al_qura),
  City('riyadh', 'الرياض', 'Riyadh', 24.7136, 46.6753, CalculationMethod.umm_al_qura),
  City('dammam', 'الدمام', 'Dammam', 26.4207, 50.0888, CalculationMethod.umm_al_qura),
  City('taif', 'الطائف', 'Taif', 21.2703, 40.4158, CalculationMethod.umm_al_qura),
  City('abha', 'أبها', 'Abha', 18.2164, 42.5053, CalculationMethod.umm_al_qura),
  // Egypt
  City('cairo', 'القاهرة', 'Cairo', 30.0444, 31.2357, CalculationMethod.egyptian),
  City('giza', 'الجيزة', 'Giza', 30.0131, 31.2089, CalculationMethod.egyptian),
  City('alexandria', 'الإسكندرية', 'Alexandria', 31.2001, 29.9187, CalculationMethod.egyptian),
  City('benha', 'بنها', 'Benha', 30.4660, 31.1848, CalculationMethod.egyptian),
  City('mansoura', 'المنصورة', 'Mansoura', 31.0409, 31.3785, CalculationMethod.egyptian),
  City('assiut', 'أسيوط', 'Assiut', 27.1783, 31.1859, CalculationMethod.egyptian),
  // Gulf & Levant
  City('dubai', 'دبي', 'Dubai', 25.2048, 55.2708, CalculationMethod.dubai),
  City('abudhabi', 'أبوظبي', 'Abu Dhabi', 24.4539, 54.3773, CalculationMethod.dubai),
  City('kuwait', 'الكويت', 'Kuwait City', 29.3759, 47.9774, CalculationMethod.kuwait),
  City('doha', 'الدوحة', 'Doha', 25.2854, 51.5310, CalculationMethod.qatar),
  City('manama', 'المنامة', 'Manama', 26.2285, 50.5860, CalculationMethod.umm_al_qura),
  City('muscat', 'مسقط', 'Muscat', 23.5880, 58.3829, CalculationMethod.muslim_world_league),
  City('amman', 'عمّان', 'Amman', 31.9539, 35.9106, CalculationMethod.muslim_world_league),
  // Maghreb — Morocco / Algeria / Tunisia / Libya (MWL).
  City('casablanca', 'الدار البيضاء', 'Casablanca', 33.5731, -7.5898, CalculationMethod.muslim_world_league),
  City('rabat', 'الرباط', 'Rabat', 34.0209, -6.8416, CalculationMethod.muslim_world_league),
  City('marrakech', 'مراكش', 'Marrakech', 31.6295, -7.9811, CalculationMethod.muslim_world_league),
  City('algiers', 'الجزائر', 'Algiers', 36.7538, 3.0588, CalculationMethod.muslim_world_league),
  City('oran', 'وهران', 'Oran', 35.6971, -0.6308, CalculationMethod.muslim_world_league),
  City('tunis', 'تونس', 'Tunis', 36.8065, 10.1815, CalculationMethod.muslim_world_league),
  City('sfax', 'صفاقس', 'Sfax', 34.7406, 10.7603, CalculationMethod.muslim_world_league),
  City('tripoli', 'طرابلس', 'Tripoli', 32.8872, 13.1913, CalculationMethod.muslim_world_league),
  City('benghazi', 'بنغازي', 'Benghazi', 32.1167, 20.0667, CalculationMethod.muslim_world_league),
];

City cityById(String? id) => cities.firstWhere((c) => c.id == id, orElse: () => cities.first);
