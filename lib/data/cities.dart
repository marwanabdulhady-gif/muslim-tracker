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
];

City cityById(String? id) => cities.firstWhere((c) => c.id == id, orElse: () => cities.first);
