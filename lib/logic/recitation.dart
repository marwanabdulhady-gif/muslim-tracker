import 'dart:convert';

import 'package:http/http.dart' as http;

/// One reciter we stream (no audio files bundled in the APK).
class Reciter {
  final String id;
  final String nameAr;
  final String nameEn;
  final String server; // trailing slash, e.g. https://server8.mp3quran.net/afs/
  const Reciter(this.id, this.nameAr, this.nameEn, this.server);

  String name(String lang) => lang == 'ar' ? nameAr : nameEn;
}

/// Default reciters — famous, complete 114-surah murattal on mp3quran.net.
/// Public API, no key. Streaming only (nothing is cached on disk).
const defaultReciters = <Reciter>[
  Reciter('afasy', 'مشاري العفاسي', 'Alafasy', 'https://server8.mp3quran.net/afs/'),
  Reciter('husary', 'محمود خليل الحصري', 'Al-Husary', 'https://server13.mp3quran.net/husr/'),
  Reciter('ghamdi', 'سعد الغامدي', 'Al-Ghamdi', 'https://server7.mp3quran.net/s_gmd/'),
  Reciter('basit', 'عبد الباسط عبد الصمد', 'Abdul Basit', 'https://server7.mp3quran.net/basit/'),
];

/// Short surahs first — the grandmother path: hear a page in seconds.
const shortSurahs = <int>[1, 112, 113, 114, 103, 108, 110];

/// Zero-pad a surah number to 3 digits (1 → 001, 114 → 114).
String surahPad(int n) => n.toString().padLeft(3, '0');

/// `{server}{NNN}.mp3` — accepts servers with or without a trailing slash.
String surahUrl(Reciter r, int surah) {
  final base = r.server.endsWith('/') ? r.server : '${r.server}/';
  return '$base${surahPad(surah)}.mp3';
}

/// English language code mp3quran expects (not `en`).
String mp3Lang(String langCode) => langCode == 'ar' ? 'ar' : 'eng';

/// One surah as supplied by the source (never renamed by us).
class SurahInfo {
  final int id;
  final String nameAr;
  final String nameEn;
  const SurahInfo(this.id, this.nameAr, this.nameEn);
  String name(String lang) => lang == 'ar' ? nameAr : nameEn;
}

/// Built-in names for every surah (fallback when offline / API down).
const builtinSurahs = <SurahInfo>[
  SurahInfo(1, 'الفاتحة', 'Al-Fatiha'),
  SurahInfo(2, 'البقرة', 'Al-Baqarah'),
  SurahInfo(3, 'آل عمران', 'Ali Imran'),
  SurahInfo(4, 'النساء', 'An-Nisa'),
  SurahInfo(5, 'المائدة', 'Al-Maidah'),
  SurahInfo(6, 'الأنعام', 'Al-Anam'),
  SurahInfo(7, 'الأعراف', 'Al-Araf'),
  SurahInfo(8, 'الأنفال', 'Al-Anfal'),
  SurahInfo(9, 'التوبة', 'At-Tawbah'),
  SurahInfo(10, 'يونس', 'Yunus'),
  SurahInfo(11, 'هود', 'Hud'),
  SurahInfo(12, 'يوسف', 'Yusuf'),
  SurahInfo(13, 'الرعد', 'Ar-Rad'),
  SurahInfo(14, 'إبراهيم', 'Ibrahim'),
  SurahInfo(15, 'الحجر', 'Al-Hijr'),
  SurahInfo(16, 'النحل', 'An-Nahl'),
  SurahInfo(17, 'الإسراء', 'Al-Isra'),
  SurahInfo(18, 'الكهف', 'Al-Kahf'),
  SurahInfo(19, 'مريم', 'Maryam'),
  SurahInfo(20, 'طه', 'Ta-Ha'),
  SurahInfo(21, 'الأنبياء', 'Al-Anbiya'),
  SurahInfo(22, 'الحج', 'Al-Hajj'),
  SurahInfo(23, 'المؤمنون', 'Al-Muminun'),
  SurahInfo(24, 'النور', 'An-Nur'),
  SurahInfo(25, 'الفرقان', 'Al-Furqan'),
  SurahInfo(26, 'الشعراء', 'Ash-Shuara'),
  SurahInfo(27, 'النمل', 'An-Naml'),
  SurahInfo(28, 'القصص', 'Al-Qasas'),
  SurahInfo(29, 'العنكبوت', 'Al-Ankabut'),
  SurahInfo(30, 'الروم', 'Ar-Rum'),
  SurahInfo(31, 'لقمان', 'Luqman'),
  SurahInfo(32, 'السجدة', 'As-Sajdah'),
  SurahInfo(33, 'الأحزاب', 'Al-Ahzab'),
  SurahInfo(34, 'سبأ', 'Saba'),
  SurahInfo(35, 'فاطر', 'Fatir'),
  SurahInfo(36, 'يس', 'Ya-Sin'),
  SurahInfo(37, 'الصافات', 'As-Saffat'),
  SurahInfo(38, 'ص', 'Sad'),
  SurahInfo(39, 'الزمر', 'Az-Zumar'),
  SurahInfo(40, 'غافر', 'Ghafir'),
  SurahInfo(41, 'فصلت', 'Fussilat'),
  SurahInfo(42, 'الشورى', 'Ash-Shura'),
  SurahInfo(43, 'الزخرف', 'Az-Zukhruf'),
  SurahInfo(44, 'الدخان', 'Ad-Dukhan'),
  SurahInfo(45, 'الجاثية', 'Al-Jathiyah'),
  SurahInfo(46, 'الأحقاف', 'Al-Ahqaf'),
  SurahInfo(47, 'محمد', 'Muhammad'),
  SurahInfo(48, 'الفتح', 'Al-Fath'),
  SurahInfo(49, 'الحجرات', 'Al-Hujurat'),
  SurahInfo(50, 'ق', 'Qaf'),
  SurahInfo(51, 'الذاريات', 'Adh-Dhariyat'),
  SurahInfo(52, 'الطور', 'At-Tur'),
  SurahInfo(53, 'النجم', 'An-Najm'),
  SurahInfo(54, 'القمر', 'Al-Qamar'),
  SurahInfo(55, 'الرحمن', 'Ar-Rahman'),
  SurahInfo(56, 'الواقعة', 'Al-Waqiah'),
  SurahInfo(57, 'الحديد', 'Al-Hadid'),
  SurahInfo(58, 'المجادلة', 'Al-Mujadila'),
  SurahInfo(59, 'الحشر', 'Al-Hashr'),
  SurahInfo(60, 'الممتحنة', 'Al-Mumtahanah'),
  SurahInfo(61, 'الصف', 'As-Saff'),
  SurahInfo(62, 'الجمعة', 'Al-Jumuah'),
  SurahInfo(63, 'المنافقون', 'Al-Munafiqun'),
  SurahInfo(64, 'التغابن', 'At-Taghabun'),
  SurahInfo(65, 'الطلاق', 'At-Talaq'),
  SurahInfo(66, 'التحريم', 'At-Tahrim'),
  SurahInfo(67, 'الملك', 'Al-Mulk'),
  SurahInfo(68, 'القلم', 'Al-Qalam'),
  SurahInfo(69, 'الحاقة', 'Al-Haqqah'),
  SurahInfo(70, 'المعارج', 'Al-Maarij'),
  SurahInfo(71, 'نوح', 'Nuh'),
  SurahInfo(72, 'الجن', 'Al-Jinn'),
  SurahInfo(73, 'المزمل', 'Al-Muzzammil'),
  SurahInfo(74, 'المدثر', 'Al-Muddaththir'),
  SurahInfo(75, 'القيامة', 'Al-Qiyamah'),
  SurahInfo(76, 'الإنسان', 'Al-Insan'),
  SurahInfo(77, 'المرسلات', 'Al-Mursalat'),
  SurahInfo(78, 'النبأ', 'An-Naba'),
  SurahInfo(79, 'النازعات', 'An-Naziat'),
  SurahInfo(80, 'عبس', 'Abasa'),
  SurahInfo(81, 'التكوير', 'At-Takwir'),
  SurahInfo(82, 'الإنفطار', 'Al-Infitar'),
  SurahInfo(83, 'المطففين', 'Al-Mutaffifin'),
  SurahInfo(84, 'الانشقاق', 'Al-Inshiqaq'),
  SurahInfo(85, 'البروج', 'Al-Buruj'),
  SurahInfo(86, 'الطارق', 'At-Tariq'),
  SurahInfo(87, 'الأعلى', 'Al-Ala'),
  SurahInfo(88, 'الغاشية', 'Al-Ghashiyah'),
  SurahInfo(89, 'الفجر', 'Al-Fajr'),
  SurahInfo(90, 'البلد', 'Al-Balad'),
  SurahInfo(91, 'الشمس', 'Ash-Shams'),
  SurahInfo(92, 'الليل', 'Al-Layl'),
  SurahInfo(93, 'الضحى', 'Ad-Duha'),
  SurahInfo(94, 'الشرح', 'Ash-Sharh'),
  SurahInfo(95, 'التين', 'At-Tin'),
  SurahInfo(96, 'العلق', 'Al-Alaq'),
  SurahInfo(97, 'القدر', 'Al-Qadr'),
  SurahInfo(98, 'البينة', 'Al-Bayyinah'),
  SurahInfo(99, 'الزلزلة', 'Az-Zalzalah'),
  SurahInfo(100, 'العاديات', 'Al-Adiyat'),
  SurahInfo(101, 'القارعة', 'Al-Qariah'),
  SurahInfo(102, 'التكاثر', 'At-Takathur'),
  SurahInfo(103, 'العصر', 'Al-Asr'),
  SurahInfo(104, 'الهمزة', 'Al-Humazah'),
  SurahInfo(105, 'الفيل', 'Al-Fil'),
  SurahInfo(106, 'قريش', 'Quraysh'),
  SurahInfo(107, 'الماعون', 'Al-Maun'),
  SurahInfo(108, 'الكوثر', 'Al-Kawthar'),
  SurahInfo(109, 'الكافرون', 'Al-Kafirun'),
  SurahInfo(110, 'النصر', 'An-Nasr'),
  SurahInfo(111, 'المسد', 'Al-Masad'),
  SurahInfo(112, 'الإخلاص', 'Al-Ikhlas'),
  SurahInfo(113, 'الفلق', 'Al-Falaq'),
  SurahInfo(114, 'الناس', 'An-Nas'),
];

SurahInfo surahById(int id) => builtinSurahs.firstWhere(
      (s) => s.id == id,
      orElse: () => builtinSurahs.first,
    );

/// Gateway boundary so tests never touch the network.
abstract class RecitationGateway {
  Future<List<SurahInfo>> surahs(String langCode);
}

/// mp3quran.net v3 — public, key-free. Falls back to [builtinSurahs] on any failure.
class Mp3QuranGateway implements RecitationGateway {
  final http.Client client;
  Mp3QuranGateway({http.Client? client}) : client = client ?? http.Client();

  @override
  Future<List<SurahInfo>> surahs(String langCode) async {
    try {
      final uri = Uri.parse('https://www.mp3quran.net/api/v3/suwar?language=${mp3Lang(langCode)}');
      final res = await client.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return builtinSurahs;
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      final list = body is Map ? body['suwar'] : null;
      if (list is! List || list.isEmpty) return builtinSurahs;
      final out = <SurahInfo>[];
      for (final row in list) {
        if (row is! Map) continue;
        final id = int.tryParse('${row['id']}') ?? 0;
        final name = (row['name'] ?? '').toString().trim();
        if (id < 1 || id > 114 || name.isEmpty) continue;
        final ar = langCode == 'ar' ? name : (row['name_ar'] ?? '').toString();
        final en = langCode != 'ar' ? name : (row['name_en'] ?? '').toString();
        out.add(SurahInfo(
          id,
          ar.isEmpty ? surahById(id).nameAr : ar,
          en.isEmpty ? surahById(id).nameEn : en,
        ));
      }
      if (out.length < 114) return builtinSurahs;
      out.sort((a, b) => a.id.compareTo(b.id));
      return out;
    } catch (_) {
      return builtinSurahs;
    }
  }
}
