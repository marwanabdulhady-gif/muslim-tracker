class QuranData {
  static const Map<int, List<Map<String, String>>> juzToSurahsVector = {
     1: [{'en': 'Al-Fatiha', 'ar': 'الفاتحة'}, {'en': 'Al-Baqarah', 'ar': 'البقرة'}],
     2: [{'en': 'Al-Baqarah', 'ar': 'البقرة'}],
     3: [{'en': 'Al-Baqarah', 'ar': 'البقرة'}, {'en': 'Ali Imran', 'ar': 'آل عمران'}],
     4: [{'en': 'Ali Imran', 'ar': 'آل عمران'}, {'en': 'An-Nisa', 'ar': 'النساء'}],
     5: [{'en': 'An-Nisa', 'ar': 'النساء'}],
     6: [{'en': 'An-Nisa', 'ar': 'النساء'}, {'en': 'Al-Ma\'idah', 'ar': 'المائدة'}],
     7: [{'en': 'Al-Ma\'idah', 'ar': 'المائدة'}, {'en': 'Al-An\'am', 'ar': 'الأنعام'}],
     8: [{'en': 'Al-An\'am', 'ar': 'الأنعام'}, {'en': 'Al-A\'raf', 'ar': 'الأعراف'}],
     9: [{'en': 'Al-A\'raf', 'ar': 'الأعراف'}, {'en': 'Al-Anfal', 'ar': 'الأنفال'}],
     10: [{'en': 'Al-Anfal', 'ar': 'الأنفال'}, {'en': 'At-Tawbah', 'ar': 'التوبة'}],
     11: [{'en': 'At-Tawbah', 'ar': 'التوبة'}, {'en': 'Yunus', 'ar': 'يونس'}, {'en': 'Hud', 'ar': 'هود'}],
     12: [{'en': 'Hud', 'ar': 'هود'}, {'en': 'Yusuf', 'ar': 'يوسف'}],
     13: [{'en': 'Yusuf', 'ar': 'يوسف'}, {'en': 'Ar-Ra\'d', 'ar': 'الرعد'}, {'en': 'Ibrahim', 'ar': 'إبراهيم'}],
     14: [{'en': 'Ibrahim', 'ar': 'إبراهيم'}, {'en': 'Al-Hijr', 'ar': 'الحجر'}, {'en': 'An-Nahl', 'ar': 'النحل'}],
     15: [{'en': 'Al-Isra', 'ar': 'الإسراء'}, {'en': 'Al-Kahf', 'ar': 'الكهف'}],
     16: [{'en': 'Al-Kahf', 'ar': 'الكهف'}, {'en': 'Maryam', 'ar': 'مريم'}, {'en': 'Ta-Ha', 'ar': 'طه'}],
     17: [{'en': 'Al-Anbiya', 'ar': 'الأنبياء'}, {'en': 'Al-Hajj', 'ar': 'الحج'}],
     18: [{'en': 'Al-Mu\'minun', 'ar': 'المؤمنون'}, {'en': 'An-Nur', 'ar': 'النور'}, {'en': 'Al-Furqan', 'ar': 'الفرقان'}],
     19: [{'en': 'Al-Furqan', 'ar': 'الفرقان'}, {'en': 'Ash-Shu\'ara', 'ar': 'الشعراء'}, {'en': 'An-Naml', 'ar': 'النمل'}],
     20: [{'en': 'An-Naml', 'ar': 'النمل'}, {'en': 'Al-Qasas', 'ar': 'القصص'}, {'en': 'Al-Ankabut', 'ar': 'العنكبوت'}],
     21: [{'en': 'Al-Ankabut', 'ar': 'العنكبوت'}, {'en': 'Ar-Rum', 'ar': 'الروم'}, {'en': 'Luqman', 'ar': 'لقمان'}, {'en': 'As-Sajdah', 'ar': 'السجدة'}, {'en': 'Al-Ahzab', 'ar': 'الأحزاب'}],
     22: [{'en': 'Al-Ahzab', 'ar': 'الأحزاب'}, {'en': 'Saba', 'ar': 'سبأ'}, {'en': 'Fatir', 'ar': 'فاطر'}, {'en': 'Ya-Sin', 'ar': 'يس'}],
     23: [{'en': 'Ya-Sin', 'ar': 'يس'}, {'en': 'As-Saffat', 'ar': 'الصافات'}, {'en': 'Sad', 'ar': 'ص'}, {'en': 'Az-Zumar', 'ar': 'الزمر'}],
     24: [{'en': 'Az-Zumar', 'ar': 'الزمر'}, {'en': 'Ghafir', 'ar': 'غافر'}, {'en': 'Fussilat', 'ar': 'فصلت'}],
     25: [{'en': 'Fussilat', 'ar': 'فصلت'}, {'en': 'Ash-Shura', 'ar': 'الشورى'}, {'en': 'Az-Zukhruf', 'ar': 'الزخرف'}, {'en': 'Ad-Dukhan', 'ar': 'الدخان'}, {'en': 'Al-Jathiyah', 'ar': 'الجاثية'}],
     26: [{'en': 'Al-Ahqaf', 'ar': 'الأحقاف'}, {'en': 'Muhammad', 'ar': 'محمد'}, {'en': 'Al-Fath', 'ar': 'الفتح'}, {'en': 'Al-Hujurat', 'ar': 'الحجرات'}, {'en': 'Qaf', 'ar': 'ق'}, {'en': 'Adh-Dhariyat', 'ar': 'الذاريات'}],
     27: [{'en': 'Adh-Dhariyat', 'ar': 'الذاريات'}, {'en': 'At-Tur', 'ar': 'الطور'}, {'en': 'An-Najm', 'ar': 'النجم'}, {'en': 'Al-Qamar', 'ar': 'القمر'}, {'en': 'Ar-Rahman', 'ar': 'الرحمن'}, {'en': 'Al-Waqi\'ah', 'ar': 'الواقعة'}, {'en': 'Al-Hadid', 'ar': 'الحديد'}],
     28: [{'en': 'Al-Mujadila', 'ar': 'المجادلة'}, {'en': 'Al-Hashr', 'ar': 'الحشر'}, {'en': 'Al-Mumtahanah', 'ar': 'الممتحنة'}, {'en': 'As-Saff', 'ar': 'الصف'}, {'en': 'Al-Jumu\'ah', 'ar': 'الجمعة'}, {'en': 'Al-Munafiqun', 'ar': 'المنافقون'}, {'en': 'At-Taghabun', 'ar': 'التغابن'}, {'en': 'At-Talaq', 'ar': 'الطلاق'}, {'en': 'At-Tahrim', 'ar': 'التحريم'}],
     29: [{'en': 'Al-Mulk', 'ar': 'الملك'}, {'en': 'Al-Qalam', 'ar': 'القلم'}, {'en': 'Al-Haqqah', 'ar': 'الحاقة'}, {'en': 'Al-Ma\'arij', 'ar': 'المعارج'}, {'en': 'Nuh', 'ar': 'نوح'}, {'en': 'Al-Jinn', 'ar': 'الجن'}, {'en': 'Al-Muzzammil', 'ar': 'المزمل'}, {'en': 'Al-Muddaththir', 'ar': 'المدثر'}, {'en': 'Al-Qiyamah', 'ar': 'القيامة'}, {'en': 'Al-Insan', 'ar': 'الإنسان'}, {'en': 'Al-Mursalat', 'ar': 'المرسلات'}],
     30: [{'en': 'An-Naba', 'ar': 'النبأ'}, {'en': 'An-Nazi\'at', 'ar': 'النازعات'}, {'en': 'Abasa', 'ar': 'عبس'}, {'en': 'At-Takwir', 'ar': 'التكوير'}, {'en': 'Al-Infitar', 'ar': 'الإنفطار'}, {'en': 'Al-Mutaffifin', 'ar': 'المطففين'}, {'en': 'Al-Inshiqaq', 'ar': 'الإنشقاق'}, {'en': 'Al-Buruj', 'ar': 'البروج'}, {'en': 'At-Tariq', 'ar': 'الطارق'}, {'en': 'Al-A\'la', 'ar': 'الأعلى'}, {'en': 'Al-Ghashiyah', 'ar': 'الغاشية'}, {'en': 'Al-Fajr', 'ar': 'الفجر'}, {'en': 'Al-Balad', 'ar': 'البلد'}, {'en': 'Ash-Shams', 'ar': 'الشمس'}, {'en': 'Al-Layl', 'ar': 'الليل'}, {'en': 'Ad-Duha', 'ar': 'الضحى'}, {'en': 'Ash-Sharh', 'ar': 'الشرح'}, {'en': 'At-Tin', 'ar': 'التين'}, {'en': 'Al-Alaq', 'ar': 'العلق'}, {'en': 'Al-Qadr', 'ar': 'القدر'}, {'en': 'Al-Bayyinah', 'ar': 'البينة'}, {'en': 'Az-Zalzalah', 'ar': 'الزلزلة'}, {'en': 'Al-Adiyat', 'ar': 'العاديات'}, {'en': 'Al-Qari\'ah', 'ar': 'القارعة'}, {'en': 'At-Takathur', 'ar': 'التكاثر'}, {'en': 'Al-Asr', 'ar': 'العصر'}, {'en': 'Al-Humazah', 'ar': 'الهمزة'}, {'en': 'Al-Fil', 'ar': 'الفيل'}, {'en': 'Quraysh', 'ar': 'قريش'}, {'en': 'Al-Ma\'un', 'ar': 'الماعون'}, {'en': 'Al-Kawthar', 'ar': 'الكوثر'}, {'en': 'Al-Kafirun', 'ar': 'الكافرون'}, {'en': 'An-Nasr', 'ar': 'النصر'}, {'en': 'Al-Masad', 'ar': 'المسد'}, {'en': 'Al-Ikhlas', 'ar': 'الإخلاص'}, {'en': 'Al-Falaq', 'ar': 'الفلق'}, {'en': 'An-Nas', 'ar': 'الناس'}]
  };

  static List<String> getSurahsForJuz(int juz, String langCode) {
    // Default to English if anything goes wrong or langCode not found
    final surahs = juzToSurahsVector[juz] ?? [];
    return surahs.map((e) => e[langCode] ?? e['en']!).toList();
  }
}
