import 'dialect_profile.dart';

/// What's baked for Eid al-Fitr, as the room draws it.
enum EidSweet { kahk, maamoul, makroud, gazelleHorn, dabyaza, sfenz }

/// What people of a dialect say and lay on the table in the seasons, so the
/// coach's words and its room belong to the same place. Names only from what
/// was found published about each country; a gap is left as a gap.
///
/// Sources: aljazeera.net (Eid wishes 2019, Eid food 2022, who wakes people
/// for suhoor 2026), arabicpost.net (Eid in the Maghreb 2023), al-ain.com
/// (Eid in Tunisia, Algerian sweets), al-madina.com (dabyaza), sabq.org (how
/// the sheep is dressed up), gate.ahram.org.eg (Ramadan dishes, names of Eid).
class Customs {
  final String wish; // on both feasts
  final String adha; // what Eid al-Adha is called
  final EidSweet sweet;
  final String sweetName;
  final String iftar; // known for it in Ramadan
  final String waker; // who goes round before suhoor

  /// Henna on its forehead, kohl round its eyes.
  final bool henna, kohl;
  const Customs({
    required this.wish,
    this.adha = 'عيد الأضحى',
    required this.sweet,
    required this.sweetName,
    required this.iftar,
    this.waker = 'المسحراتي',
    this.henna = false,
    this.kohl = false,
  });

  static Customs of(Dialect d) => switch (d) {
        Dialect.egyptian => const Customs(wish: 'كل سنة وأنتم طيبين', sweet: EidSweet.kahk, sweetName: 'الكحك', iftar: 'الخشاف وقمر الدين والكنافة', henna: true),
        Dialect.hijazi => const Customs(wish: 'عساكم من عواده', sweet: EidSweet.dabyaza, sweetName: 'الدبيازة مع الشريك', iftar: 'التمر والسوبيا', waker: 'المسحّر'),
        Dialect.gulf => const Customs(wish: 'عساكم من عواده', sweet: EidSweet.maamoul, sweetName: 'الكليجة', iftar: 'الهريس واللقيمات', waker: 'أبو طبيلة'),
        Dialect.levantine => const Customs(wish: 'كل عام وأنتم بخير', sweet: EidSweet.maamoul, sweetName: 'المعمول', iftar: 'قمر الدين والفتوش والقطايف', waker: 'المسحّر'),
        Dialect.algerian => const Customs(wish: 'صحّ عيدكم', adha: 'العيد الكبير', sweet: EidSweet.makroud, sweetName: 'المقروط', iftar: 'الحريرة والبوراك وقلب اللوز', waker: 'بوطبيلة', henna: true),
        Dialect.moroccan => const Customs(wish: 'مبارك عواشركم', adha: 'العيد الكبير', sweet: EidSweet.gazelleHorn, sweetName: 'كعب الغزال', iftar: 'الحريرة والشباكية', waker: 'النفّار', henna: true),
        Dialect.tunisian => const Customs(wish: 'سنين دايمة', adha: 'العيد الكبير', sweet: EidSweet.makroud, sweetName: 'المقروض', iftar: 'الشوربة والبريك', waker: 'بوطبيلة'),
        Dialect.libyan => const Customs(wish: 'عيدكم مبارك', adha: 'العيد الكبير', sweet: EidSweet.sfenz, sweetName: 'السفنز', iftar: 'التمر والشوربة', kohl: true),
        Dialect.formal => const Customs(wish: 'عيد مبارك', sweet: EidSweet.maamoul, sweetName: 'المعمول', iftar: 'التمر والماء'),
      };

  /// For the coach's instructions in a season, so it doesn't talk about kahk
  /// to someone who grew up on makroud.
  String get forCoach => 'عادات أهل هذه اللهجة إن جاءت سيرتها: التهنئة بالعيد «$wish»، ويسمّونه «$adha»، وحلوى عيد الفطر $sweetName، وعلى إفطار رمضان $iftar، ويوقظهم للسحور $waker. لا تذكر عادات غيرها إلا إذا سُئلت.';
}
