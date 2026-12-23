import '../logic/companion.dart' show Say;

/// The words of the sleep, phone and movement pages. What the coach says is in
/// logic/wellbeing.dart.
abstract final class WellWords {
  static const title = Say('نومك وموبايلك وحركتك', 'Sleep, phone and movement');
  static const invite = Say('أتابع معاك نومك ووقت الموبايل؟', 'Shall I keep an eye on your sleep and phone time?', 'أتابع معاكِ نومك ووقت الموبايل؟');
  static const inviteSub = Say('وأفكّرك تنام بدري، وتسيبه شوية، وتتحرك.', "I'll remind you to sleep early, take breaks and move.", 'وأفكّرك تنامي بدري، وتسيبيه شوية، وتتحركي.');
  static const start = Say('يلا نبدأ', "Let's start");
  static const notNow = Say('مش دلوقتي', 'Not now');

  static const askTitle = Say('محتاج إذن واحد', 'One permission is needed', 'محتاجة إذن واحد');
  static const ask = Say(
      'هتفتح صفحة في إعدادات الموبايل. اختار كُرّاستي وشغّل السماح.\n\nأنا باخد منها مواعيد فتح الموبايل وقفله بس، مش بشوف فاتح إيه. والمواعيد دي بتفضل على موبايلك.',
      "A page of your phone's settings will open. Choose Korrasti and allow it.\n\nI only take when the phone was opened and closed, not what you opened. It stays on your phone.",
      'هتفتح صفحة في إعدادات الموبايل. اختاري كُرّاستي وشغّلي السماح.\n\nأنا باخد منها مواعيد فتح الموبايل وقفله بس، مش بشوف فاتحة إيه. والمواعيد دي بتفضل على موبايلك.');
  static const askGo = Say('افتح الصفحة', 'Open the page', 'افتحي الصفحة');

  static const noAccess = Say('الإذن لسه مقفول، فمش هعرف وقت الموبايل ولا أحسب نومك لوحدي. تقدر تكتب نومك بإيدك.',
      "The permission is still off, so I can't tell your phone time or work out your sleep. You can write your sleep yourself.",
      'الإذن لسه مقفول، فمش هعرف وقت الموبايل ولا أحسب نومك لوحدي. تقدري تكتبي نومك بإيدك.');
  static const blocked = Say('لو الموبايل رفض يفتحه، ادخل معلومات التطبيق، ومن النقط اللي فوق اختار «السماح بالإعدادات المقيّدة»، وجرّب تاني.',
      'If the phone refuses, open App info, choose “Allow restricted settings” from the dots at the top, and try again.',
      'لو الموبايل رفض يفتحه، ادخلي معلومات التطبيق، ومن النقط اللي فوق اختاري «السماح بالإعدادات المقيّدة»، وجرّبي تاني.');
  static const appInfo = Say('معلومات التطبيق', 'App info');

  static const sleep = Say('نوم', 'Sleep'), phone = Say('موبايل', 'Phone'), move = Say('حركة', 'Movement');
  static const guess = Say('شكلك نمت {a} وصحيت {b}. مظبوط؟', 'Looks like you slept at {a} and woke at {b}. Right?', 'شكلك نمتِ {a} وصحيتي {b}. مظبوط؟');
  static const right = Say('مظبوط', "That's right");
  static const fix = Say('أعدّلها', 'Change it');
  static const tellSleep = Say('أكتب نومي', 'Write my sleep');
  static const sleptAt = Say('نمت إمتى؟', 'When did you sleep?', 'نمتِ إمتى؟');
  static const wokeAt = Say('صحيت إمتى؟', 'When did you wake up?', 'صحيتي إمتى؟');
  static const oddTimes = Say('المواعيد دي مش راكبة على بعض. جرّب تاني.', "Those times don't fit together. Try again.", 'المواعيد دي مش راكبة على بعض. جرّبي تاني.');

  static const week = Say('نومك آخر 7 أيام', 'Your last 7 nights');
  static const weekEmpty = Say('هنا هيبان نومك يوم بيوم.', 'Your nights will show here, day by day.');
  static const guessNote = Say('ده تقدير من مواعيد استخدام الموبايل، مش قياس.', 'An estimate from when the phone was in use, not a measurement.');

  static const reminders = Say('أفكّرك بإيه؟', 'What shall I remind you of?');
  static const bedOn = Say('تنام في معادك', 'Sleeping on time', 'تنامي في معادك');
  static const bedOnSub = Say('لو لسه على الموبايل بعد المعاد', "If you're still on the phone after bedtime");
  static const bedAt = Say('عايز أنام الساعة', 'I want to sleep at', 'عايزة أنام الساعة');
  static const breaksOn = Say('تسيب الموبايل شوية', 'Breaks from the phone', 'تسيبي الموبايل شوية');
  static const breaksOnSub = Say('لو قعدت عليه من غير ما تسيبه', "If you've been on it without a break", 'لو قعدتي عليه من غير ما تسيبيه');
  static const minutes = Say('{m} دقيقة', '{m} min');
  static const moveOn = Say('تتحرك شوية', 'Moving a little', 'تتحركي شوية');
  static const moveOnSub = Say('مرة في اليوم، لو ما سجّلتش حركة', "Once a day, if you haven't logged any", 'مرة في اليوم، لو ما سجّلتيش حركة');

  static const off = Say('وقّف المتابعة', 'Stop keeping track', 'وقّفي المتابعة');
  static const wipe = Say('امسح اللي اتسجل', 'Delete what was kept', 'امسحي اللي اتسجل');
  static const wipeAsk = Say('هنمسح كل مواعيد النوم ووقت الموبايل من هنا. مش هترجع تاني.', 'This removes all sleep and phone times from here, for good.');
  static const cancel = Say('لأ', 'No');
}
