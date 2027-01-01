import '../logic/room_look.dart';

/// The fifteen houses and thirty outfits of the 3D book («بيوت المرشد»), in
/// the same order as the coach's `CoachLook.person` and the atlas. Its drawings are
/// printed out of the 3D scene (`scene/src/print.ts`) into `assets/three/`
/// so the app can show and pick between them offline, as the journal's own
/// room and coach attire: a pick here changes the real room and the coach.
class ThreeSceneCountry {
  final String id, ar, en, houseAr, houseEn, wearM, wearF;
  final RoomLook room;
  final int person;

  /// Its house cut open, its man and its woman in the clothes of the country
  /// (a woman's picture is drawn in its wrap), and the room of its house.
  String get houseAsset => 'assets/three/${id}_house.webp';
  String personAsset({required bool her}) => 'assets/three/${id}_${her ? 'f' : 'm'}_person.webp';
  String get roomAsset => 'assets/three/${id}_room.webp';

  const ThreeSceneCountry(this.id, this.ar, this.en, this.houseAr, this.houseEn, this.wearM, this.wearF, this.room, this.person);
}

/// The coach's own two rooms in the 3D book, before any country's house.
const threeSceneGuideHis = 'assets/three/guide_his_room.webp';
const threeSceneGuideHers = 'assets/three/guide_hers_room.webp';

const threeSceneCountries = [
  ThreeSceneCountry('egypt', 'مصر', 'Egypt', 'البيت الريفي', 'Country house', 'جلابية وطاقية مشغولة', 'جلابية مطرّزة وطرحة مشجّرة', RoomLook.egypt, 0),
  ThreeSceneCountry('saudi', 'السعودية', 'Saudi Arabia', 'البيت النجدي', 'Najdi house', 'ثوب وشماغ وعقال', 'عباية بتطريز ذهبي', RoomLook.sa, 1),
  ThreeSceneCountry('syria', 'سوريا', 'Syria', 'البيت الدمشقي', 'Damascene house', 'شروال وصدرية وعمّة', 'قفطان دمشقي منقوش', RoomLook.sy, 2),
  ThreeSceneCountry('morocco', 'المغرب', 'Morocco', 'الرياض المغربي', 'Moroccan riad', 'جلّابة بقُب وطربوش', 'قفطان أخضر ومضمّة ذهبية', RoomLook.ma, 3),
  ThreeSceneCountry('iraq', 'العراق', 'Iraq', 'البيت البغدادي', 'Baghdadi house', 'دشداشة وسترة وعرقجين', 'ثوب كحلي بتطريز فيروزي', RoomLook.iq, 4),
  ThreeSceneCountry('yemen', 'اليمن', 'Yemen', 'البيت الصنعاني', 'Sana\'a house', 'معوز وشال وعمامة', 'ثوب صنعاني وعصبة بعملات', RoomLook.ye, 5),
  ThreeSceneCountry('palestine', 'فلسطين', 'Palestine', 'البيت الحجري', 'Stone house', 'قمباز وكوفية', 'ثوب فلّاحي بالتطريز', RoomLook.ps, 6),
  ThreeSceneCountry('sudan', 'السودان', 'Sudan', 'البيت الطيني', 'Mud house', 'جلابية بيضا وعمّة كبيرة', 'توب سوداني', RoomLook.sd, 7),
  ThreeSceneCountry('tunisia', 'تونس', 'Tunisia', 'سيدي بو سعيد', 'Sidi Bou Said', 'جبّة قصيرة وشاشية', 'ثوب أبيض بتطريز أزرق', RoomLook.tn, 8),
  ThreeSceneCountry('japan', 'اليابان', 'Japan', 'بيت الماتشيا', 'Machiya house', 'كيمونو وهاوري', 'كيمونو بحزام أوبي', RoomLook.jp, 9),
  ThreeSceneCountry('korea', 'كوريا', 'Korea', 'بيت الهانوك', 'Hanok house', 'دوروماغي وقبعة غات', 'هانبوك وردي وأخضر', RoomLook.kr, 10),
  ThreeSceneCountry('turkey', 'تركيا', 'Turkey', 'الكوناك العثماني', 'Ottoman konak', 'شلوار وصدرية وطربوش', 'قفطان عثماني', RoomLook.tr, 11),
  ThreeSceneCountry('italy', 'إيطاليا', 'Italy', 'توسكانا', 'Tuscany farmhouse', 'قميص كتّان وبنطلون زيتي', 'فستان كتّان وطرحة زيتوني', RoomLook.it, 12),
  ThreeSceneCountry('india', 'الهند', 'India', 'الهافيلي', 'Haveli', 'شيرواني وشال منقوش', 'لهنغا ودوباتا برتقالي', RoomLook.ind, 13),
  ThreeSceneCountry('mexico', 'المكسيك', 'Mexico', 'كاسا تالافيرا', 'Casa Talavera', 'غوايابيرا وحزام سيرابي', 'بلوزة مطرّزة وتنّورة بورد', RoomLook.mx, 14),
];

ThreeSceneCountry threeSceneOf(String id) => threeSceneCountries.firstWhere((c) => c.id == id, orElse: () => threeSceneCountries.first);

String threeSceneId(RoomLook look) => threeSceneCountries.firstWhere((c) => c.room == look, orElse: () => threeSceneCountries.first).id;
