/// The atlas of old houses and traditional attire, from the 27-page source
/// PDF: 15 countries, each with a room plate, a whole-house cutaway, and —
/// from the layer table on its last page — the beard, hijab and accessories
/// that go with its attire. The plates themselves live in `assets/atlas/`
/// (`tool/extract_atlas.py` cuts them out of the PDF).
library;

import '../l10n/app_localizations.dart';
import '../logic/room_look.dart';
import '../widgets/illustrations/atlas_house.dart';
import '../widgets/illustrations/base.dart';

/// One country of the atlas: its two house plates, its old-house notes, and
/// how the coach dresses in its attire (see `CoachLook.person`).
class AtlasCountry {
  /// The two-letter plate id, also the name of its [RoomLook] and its asset
  /// prefix (`eg_room.jpg`, `eg_house.jpg`).
  final String id;

  /// Its place among the coach's attires: the index into the atlas order.
  final int person;

  /// The house pages: title, the three things the house is known for, and
  /// what the old building itself does.
  final String houseTitleAr, houseTitleEn;
  final String marksAr, marksEn;
  final String archAr, archEn;

  /// From the p. 27 table: beard and moustache, the modest hijab style, and
  /// the accessories that go with the attire.
  final String beardAr, beardEn;
  final String hijabAr, hijabEn;
  final String extrasAr, extrasEn;

  /// What the attire plate says this country's man, then woman, wears.
  final String attireAr, attireEn;

  const AtlasCountry({
    required this.id,
    required this.person,
    required this.houseTitleAr,
    required this.houseTitleEn,
    required this.marksAr,
    required this.marksEn,
    required this.archAr,
    required this.archEn,
    required this.beardAr,
    required this.beardEn,
    required this.hijabAr,
    required this.hijabEn,
    required this.extrasAr,
    required this.extrasEn,
    required this.attireAr,
    required this.attireEn,
  });

  /// The single room, drawn from above one corner.
  String get roomAsset => 'assets/atlas/${id}_room.jpg';

  /// The whole house, cut open on its floors.
  String get houseAsset => 'assets/atlas/${id}_house.jpg';

  RoomLook get look => RoomLook.values.byName(id == 'eg' ? 'egypt' : id);

  String houseTitle(AppLocalizations l10n) => l10n.locale.languageCode == 'ar' ? houseTitleAr : houseTitleEn;
  String marks(AppLocalizations l10n) => l10n.locale.languageCode == 'ar' ? marksAr : marksEn;
  String arch(AppLocalizations l10n) => l10n.locale.languageCode == 'ar' ? archAr : archEn;
  String beard(AppLocalizations l10n) => l10n.locale.languageCode == 'ar' ? beardAr : beardEn;
  String hijab(AppLocalizations l10n) => l10n.locale.languageCode == 'ar' ? hijabAr : hijabEn;
  String extras(AppLocalizations l10n) => l10n.locale.languageCode == 'ar' ? extrasAr : extrasEn;
  String attire(AppLocalizations l10n) => l10n.locale.languageCode == 'ar' ? attireAr : attireEn;

  /// The little hand-drawn house that stands for it on the shelf.
  IlloPainterFn get house => atlasHouse(id);
}

/// The 15 countries, in the atlas's own order.
const atlasCountries = [
  AtlasCountry(
    id: 'eg',
    person: 0,
    houseTitleAr: 'البيت الريفي القديم — مصر',
    houseTitleEn: 'The old country house — Egypt',
    marksAr: 'الفرن البلدي • المندرة • الطوب اللبن',
    marksEn: 'The village oven • the wind catcher • mud brick',
    archAr: 'جدران سميكة من الطوب اللبن عازلة للحرارة، شيش خشبي تركواز يطل على الغيطان والنخيل، وطبلية الفطار المصري: فول وجبنة وطمية وصينية شاي، مع سلّم خارجي يودي لغرفة النوم والسطح المظلل بعارشة الجريد.',
    archEn: 'Thick mud-brick walls keep the heat out; turquoise shutters look over the fields and palms. Breakfast on the tabliya — ful, cheese, tamriya and tea — and an outside stair to the bedroom and the roof shaded with palm-stalk reeds.',
    beardAr: 'دقن خفيفة + شنب مهذّب',
    beardEn: 'A light beard and a neat moustache',
    hijabAr: 'طرحة قطن مشجّرة بالطوبي والكريمي، حوافها خرز رقيقة',
    hijabEn: 'A brick-and-cream checked cotton scarf with fine beading',
    extrasAr: 'سبحة كهرمان، نظارة دائرية، ساعة جيب، شال خفيف',
    extrasEn: 'An amber misbaha, round glasses, a pocket watch, a light shawl',
    attireAr: 'جلابية مصرية كريمي وطاقية بيضاء • فستان قطني كريمي طرحة مشجّرة',    attireEn: 'A cream galabeya and white taqiyah • a cotton dress with a checked scarf',
  ),
  AtlasCountry(
    id: 'sa',
    person: 1,
    houseTitleAr: 'البيت النجدي القديم — الخليج / السعودية',
    houseTitleEn: 'The old Najdi house — the Gulf / Saudi Arabia',
    marksAr: 'المجلس الأرضي • الفرجات • المصباح',
    marksEn: 'The ground-floor majlis • triangular vents • the lamp',
    archAr: 'شرافات مسننة في الأعلى، فناء داخلي مركزي محاط بأعمدة بيضاء وسقف من خشب الأثل، جدران طينية مزخرفة بفتحات مثلثية للتهوية، والمجلس الأرضي بالجلسة العنابي والدلة والترمس.',
    archEn: 'Crenellated parapets over a central courtyard ringed by white columns and athel-wood beams; walls moulded with triangular vents, and a floor majlis of cushions, dallah coffee and lupins.',
    beardAr: 'دقن كاملة + شنب مرتب ومحدد',
    beardEn: 'A full beard, the moustache trimmed and set',
    hijabAr: 'شيلة سوداء مطعّمة بذهبي فوق بندانة داكنة',
    hijabEn: 'A black shayla inlaid with gold over a dark under-cap',
    extrasAr: 'إبزيم بشت ذهبي، دلة وفنجان، مسواك، صندل جلد',
    extrasEn: 'A gold bisht clasp, dallah and finjan, a miswak, leather sandals',
    attireAr: 'ثوب نجد أبيض وشماغ أحمر وعقال أسود • عباية نجدية سوداء بحواف ذهبية وشيلة',
    attireEn: 'A white Najd thobe with red shemagh and iqal • a black Najdi abaya with gold trim',
  ),
  AtlasCountry(
    id: 'sy',
    person: 2,
    houseTitleAr: 'البيت الدمشقي القديم — الشام / سوريا',
    houseTitleEn: 'The old Damascene house — the Levant / Syria',
    marksAr: 'البحرة • الليوان • أرض الدِيار',
    marksEn: 'The courtyard fountain • the liwan • Ard Diyar',
    archAr: 'يتوسطها بحرة محاطة بالنارنج والياسمين، معمّر الأبلق موجه للداخل يحقق الخصوصية والبرودة، أرض الدِيار مبلطة بالحجر المتعاقب، والزجاج المعشق وطاولة الصدرف الثمانية.',
    archEn: 'A fountain court ringed with bitter orange and jasmine; ablaq masonry — stone laid black and white — keeps the rooms cool and private, with patterned glass and an octagonal mother-of-pearl table.',
    beardAr: 'شنب ملتف + دقن مدورة متوسطة',
    beardEn: 'A curled moustache, a round medium beard',
    hijabAr: 'حرير وردي هادي بدانتيل أبيض رقيق',
    hijabEn: 'Quiet pink silk over thin white lace',
    extrasAr: 'ريشة عود، دبوس لؤلؤ، ياسمين',
    extrasEn: 'A rosewater oud flacon, a pearl pin, jasmine',
    attireAr: 'قميص شامي مع صدرية مطرزة وشروال تقليدي وعمة • فستان دمشقي بروكار موف هادي بدانتيل',
    attireEn: 'A Sham qamis with embroidered vest and shalwar • a Damascene brocade dress in muted mauve',
  ),
  AtlasCountry(
    id: 'ma',
    person: 3,
    houseTitleAr: 'الرياض المغربي القديم — المغرب',
    houseTitleEn: 'The old Moroccan riad — Morocco',
    marksAr: 'السطح • الزليج • وسط الدار',
    marksEn: 'The roof • zellij tile • the middle of the dar',
    archAr: 'كل الغرف تفتح على صحن داخلي مكسو بالزليج المغربي الهادئ تتوسطه نافورة نجمية وأشجار البرتقال، مع بهو الجلسة والرواق العلوي المودي لغرفة النوم والسطح المجهّز بعرشة الشاي والفوانيس النحاسية.',
    archEn: 'Every room opens onto a courtyard tiled in quiet Moroccan zellij, a star fountain at its middle among orange trees, with a roof terrace rigged for tea and its copper lanterns.',
    beardAr: 'دقن مدببة متصلة بالشنب (الجوتي)',
    beardEn: 'A pointed beard joined to the moustache',
    hijabAr: 'حجاب زعفراني وزمردي مطرز ببروش ذهبي جانبي',
    hijabEn: 'Saffron and emerald, embroidered, a gold brooch at its side',
    extrasAr: 'شارشوب حمرا، بروش أمازيغي، بلغة صفرا، كوباية شاي بنعناع',
    extrasEn: 'A red charshuf, an Amazigh brooch, yellow balgha, mint tea',
    attireAr: 'جلابب مغربي صوفي بقبة وطرطوش عنابي وبلغة صفرا • قفطان مغربي أخضر زمردي بسفيفة ذهبية',
    attireEn: 'A woolen djellaba with a burgundy fez • an emerald caftan with gold sfifa',
  ),
  AtlasCountry(
    id: 'iq',
    person: 4,
    houseTitleAr: 'البيت البغدادي القديم — العراق',
    houseTitleEn: 'The old Baghdadi house — Iraq',
    marksAr: 'السرداب • الطارمة • الشناشيل',
    marksEn: 'The sardab cellar • the tarma porch • shanasheel',
    archAr: 'بيت من الطابوق البغدادي الدافئ يلتف حول الحوش والطارمة المسقوفة بأعمدة خشبية نحيفة ودرابزين مزخرف. تبرز في الطابق العلوي الشناشيل بزجاجها الملوّن، والسرداب البارد يحفظ المأونة والجرة.',
    archEn: 'Warm Baghdadi brick winds around a court and a tarma porch on slim wooden posts. Upstairs the shanasheel bay windows in coloured glass cool and screen the rooms; below, the sardab cellar keeps jars and provisions.',
    beardAr: 'شنب عريض كلاسيكي مرفوع الطرفين',
    beardEn: 'A wide classic moustache, its ends lifted',
    hijabAr: 'كحلي وتيركواز مطرز بلفة مرتبة',
    hijabEn: 'Navy and turquoise embroidered in an ordered wrap',
    extrasAr: 'شال مربعات، استكان شاي نحاس، سبحة خشب',
    extrasEn: 'A checked shawl, a copper tea glass, a wooden misbaha',
    attireAr: 'دشداشة عراقية وجاكيت بني وطاقية • فستان عراقي كحلي بتريكواز وحجاب مطرز',
    attireEn: 'An Iraqi dishdasha with a brown jacket and taqiyah • a navy dress in turquoise with a wrapped hijab',
  ),
  AtlasCountry(
    id: 'ye',
    person: 5,
    houseTitleAr: 'البيت الصنعاني البرجي — اليمن',
    houseTitleEn: 'The tower house of Sana\u2019a — Yemen',
    marksAr: 'القضاء • القمرية • المفروج',
    marksEn: 'The qada glass room • qamariya windows • the mafraj',
    archAr: 'معمار برجي رأسي فريد يبدأ بالقاعدة الحجرية السميكة والمخازن، تعلوه طوابق الأسرة والديوان المفروش بالصوفي، ويتوّجه المفروج المضيء بالقمرية الملوّنة واطارات الجص الأبيض.',
    archEn: 'A tall tower: thick stone stores below, family floors and the divan above, crowned by the mafraj pleasure room glowing with coloured qamariya windows in white gypsum frames.',
    beardAr: 'دقن كاملة قصيرة على خط الفك',
    beardEn: 'A full short beard along the jaw',
    hijabAr: 'عنابي وكحمري بلمسة عمّالات فضية',
    hijabEn: 'Maroon and wine touched with silver work',
    extrasAr: 'جنبية مصغرة، فنجان فخار، حلي فضي',
    extrasEn: 'A small jambiya, an earthen finjan, silver jewellery',
    attireAr: 'زي يمني بالمعوز والحزام العريض والعمامة • ثوب عنابي وكحمري بعمّالات فضية',
    attireEn: 'A Yemeni ma\'waz with a wide belt and turban • a maroon dress with silver work',
  ),
  AtlasCountry(
    id: 'ps',
    person: 6,
    houseTitleAr: 'البيت الحجري القديم — فلسطين',
    houseTitleEn: 'The old stone house — Palestine',
    marksAr: 'التطريز • الطابون • العقد الحجري',
    marksEn: 'Tatreez embroidery • the taboon oven • stone arches',
    archAr: 'جدران وعقود من الحجر القدسي الدافئ تلتف حول الحوش المكسوف ببير الماء وشجرة الزيتون المعمرة، غرفة المعيشة المعمودة بوسائد، الطابون البلدي، وسلّم حجري لغرفة النوم والسطوح.',
    archEn: 'Warm Jerusalem stone vaults around a court with its well and an old olive tree; a parlour of cushions, the taboon oven, and a stone stair to the rooms and roofs.',
    beardAr: 'دقن متوسطة مع شيبة خفيفة',
    beardEn: 'A medium beard with a touch of grey',
    hijabAr: 'كريمي وزيتوني بشارب تدريز فلحي أحمر',
    hijabEn: 'Cream and olive edged in red fellahi tatreez',
    extrasAr: 'غصن زيتون، شنطة تدريز، شارشوب حمرا منسوجة',
    extrasEn: 'An olive sprig, an embroidered bag, a woven red charshuf',
    attireAr: 'ثوب فلسطيني مع صدرية مطرزة وكوفية أبيض وأسود • ثوب أسود بطرزي فلحي أحمر',
    attireEn: 'A Palestinian thobe with embroidered vest and black-and-white kufiyya • a black dress in red tatreez',
  ),
  AtlasCountry(
    id: 'sd',
    person: 7,
    houseTitleAr: 'البيت الطيني القديم — السودان',
    houseTitleEn: 'The old clay house — Sudan',
    marksAr: 'المشلعب • العنقريب • الراكوبة',
    marksEn: 'The mushla\'ab food locker • the anqareeb • the rakuba porch',
    archAr: 'حلول تبريد طبيعية ذكية في جدران الطين المزخرفة بنقوش هندسية بيضاء وفتحات تهوية علوية، تتصدرها الراكوبة المظللة بجريد النخيل، والمشلعب المعلق يحفظ الطعام بارداً.',
    archEn: 'Clay walls moulded with white geometry breathe through high vents and stay cool; the palm-thatch rakuba porch fronts them, and the hanging mushla\'ab keeps food cold.',
    beardAr: 'دقن قصيرة مدورة مع شنب مرتب',
    beardEn: 'A short round beard, the moustache combed',
    hijabAr: 'طرحة كريمي وأخضر هادي',
    hijabEn: 'A cream and calm-green tur-ha',
    extrasAr: 'خاتم فضة، جبنة قهوة فخار، مروحة سعف',
    extrasEn: 'A silver ring, an earthen coffee jebena, a palm-leaf fan',
    attireAr: 'جلابية سودانية بيضاء وعمة وشارشوب • ثوب كريمي وأخضر هادي',
    attireEn: 'A white Sudanese jalabiya with turban and charshuf • a cream and green dress',
  ),
  AtlasCountry(
    id: 'tn',
    person: 8,
    houseTitleAr: 'سيدي بو سعيد / الدار التونسية — تونس',
    houseTitleEn: 'Sidi Bou Said / the Tunisian dar — Tunisia',
    marksAr: 'المجنونة • الخزف الأزرق • وسط الدار',
    marksEn: 'Bougainvillea • blue tile • the middle of the dar',
    archAr: 'جدران بيضاء منحنية تعكس الشمس وتبرز زرقة الأبواب والشبابيك والدرابزين الحديدي، مع كسوة الخزف التونسي الأزرق والأصفر وشلالات المجنونة الوردية وأشجار الليمون.',
    archEn: 'Curved white walls throw back the sun and set off the blue of doors, grilles and railings; blue-and-yellow tile, falls of bougainvillea and lemon trees.',
    beardAr: 'ذقن خفيفة + شنب رفيع محدد',
    beardEn: 'A light chin, a fine set moustache',
    hijabAr: 'كتان أبيض وأزرق سماوي ببروش خزفي',
    hijabEn: 'White linen and sky blue with a ceramic brooch',
    extrasAr: 'ياسمين تونسي، عصفور خزف أزرق، سلة قش',
    extrasEn: 'Tunisian jasmine, a blue ceramic bird, a straw basket',
    attireAr: 'فرملة تونسية حمراء مطرزة بالذهبي وشاشية • فستان أبيض بتريز أزرق سماوي',
    attireEn: 'A red Tunisian frimla with gold embroidery and chechia • a white dress in sky-blue stitch',
  ),
  AtlasCountry(
    id: 'jp',
    person: 9,
    houseTitleAr: 'بيت «الماتشيا» — اليابان (كيوتو)',
    houseTitleEn: 'The machiya house — Japan (Kyoto)',
    marksAr: 'التاتامي • الشوجي • تسوبونيوا',
    marksEn: 'Tatami • shoji screens • tsuboniwa',
    archAr: 'هيكل خشبي دافئ وجدران طينية وأبواب ورقية منزلقة تفتح على ممشى إنجاوا يطل على حديقة تسوبونيوا المصغرة بفانوسها الحجري وحوض الشوجي، والسلّم الصندوقي ذو الأدراج (دوما).',
    archEn: 'A warm timber frame with clay walls and paper shoji doors sliding open to an engawa walk over the tsuboniwa courtyard garden — its stone lantern, its basin — and a boxed stair of drawers (tansu).',
    beardAr: 'وش أملس، شنب خفيف اختياري',
    beardEn: 'A smooth face, an optional whisper of a moustache',
    hijabAr: 'كحلي وكريمي بزهرة ساكورا ودبوس خشب',
    hijabEn: 'Navy and cream with a sakura flower and wooden pin',
    extrasAr: 'مروحة ورقية، مضرب ماتشا، عقدة كحلي، جيتا',
    extrasEn: 'A paper fan, a matcha whisk, a navy knot, geta',
    attireAr: 'كيمونو وهاؤري ياباني كحلي مع جيتا • فستان مستوحى من الكيمونو الكحلي بحجاب ساكورا',
    attireEn: 'A navy kimono and haori with geta • a kimono-inspired dress with a sakura hijab',
  ),
  AtlasCountry(
    id: 'kr',
    person: 10,
    houseTitleAr: 'بيت «الهانوك» التقليدي — كوريا',
    houseTitleEn: 'The traditional hanok — Korea',
    marksAr: 'الدايتشيونج • الأوندول • المادانج',
    marksEn: 'The daecheong • ondol floor • the madang yard',
    archAr: 'بيت خشبي من الصنوبر مجمّع بلا مسامير تحت سقف القراميد المنحني على شكل حرف، منصة الجرار الفخارية (مادانج) حول فناء الحصى، والمطبخ بموقد الحجر (أوندول) يدفّع أرضياً.',
    archEn: 'A pine house joined without nails under a gently curved tiled roof; jar platforms (jangdokdae) around the gravel court, and the kitchen\u2019s stone hearth (ondol) warming the floor.',
    beardAr: 'خصلة ذقن مدببة + شنب رفيع',
    beardEn: 'A pointed tuft of chin, a fine moustache',
    hijabAr: 'حرير خوخي وأخضر باستيل بفيونكة جانبية',
    hijabEn: 'Peach silk and pastel green, a ribbon at its side',
    extrasAr: 'تعليقة نوريغاي، خاتم يشم، فيونكة ساتان، سيلادون',
    extrasEn: 'A norigae charm, a jade ring, a satin ribbon, celadon',
    attireAr: 'هانبوك كوري مع قبعة جات التقليدية • هانبوك خوخي وأخضر باستيل بحجاب بفيونكة',
    attireEn: 'A Korean hanbok with the traditional gat • a peach and pastel hanbok with a ribboned hijab',
  ),
  AtlasCountry(
    id: 'tr',
    person: 11,
    houseTitleAr: '«الكوناك» العثماني الخشبي — تركيا',
    houseTitleEn: 'The Ottoman wooden konak — Turkey',
    marksAr: 'الجُمبا • السيدِر • صحون الإزنيق',
    marksEn: 'Cumba bay windows • the sedir • İznik tiles',
    archAr: 'دور أرضي حجري يضم فناء الورد والنافورة والمطبخ المزين بالأواني النحاسية وصحون الإزنيق، يعله الطابق الخشبي البارز بنوافذ مقوّسة، ومقاعد السيدِر المكسوة بالأقمشة الحمراء.',
    archEn: 'A stone ground floor keeps the rose courtyard, the fountain and the kitchen of copper ware and İznik plates; the jettied wooden floor above bows out on cumba bay windows, red-clothed sedir seats below.',
    beardAr: 'دقن مربعة + شنب عثماني كثيف',
    beardEn: 'A square beard, a thick Ottoman moustache',
    hijabAr: 'حرير قرمزي وكريمي بحواف أويا (دانتيل إبرة)',
    hijabEn: 'Crimson and cream silk edged in oya needle lace',
    extrasAr: 'كوباية شاي توليب، خرزة زرقا، هلال نحاس، كليم',
    extrasEn: 'A tulip tea glass, a blue nazar bead, a copper crescent, a kilim',
    attireAr: 'زي عثماني بصدرية قرمزية وطرطوش • قفطان عثماني عنابي بحجاب باتراف أويا',
    attireEn: 'An Ottoman suit with crimson vest and fez • an Ottoman caftan with an oya-edged hijab',
  ),
  AtlasCountry(
    id: 'it',
    person: 12,
    houseTitleAr: 'البيت الحجري — إيطاليا (توسكانا)',
    houseTitleEn: 'The stone house — Italy (Tuscany)',
    marksAr: 'التيراكوتا • عريشة العنب • الموكا',
    marksEn: 'Terracotta • the vine pergola • the moka pot',
    archAr: 'جدران من الحجر الرملي الدافئ وأرضيات تيراكوتا وشيش خشبي أخضر زيتوني يطل على تلال توسكانا وأشجار السرو، تراساً مظللاً بعريشة العنب وسلماً حجرياً خارجياً ومطبخاً دافئاً بموقد حجري وابريق موكا.',
    archEn: 'Warm sandstone walls, terracotta floors and olive-green shutters over the hills and cypresses; a shaded terrace under a vine pergola, an outside stone stair, and a hearth with its moka pot.',
    beardAr: 'دقن خفيفة متدرجة مع شنب معبر',
    beardEn: 'A light fading beard, an expressive moustache',
    hijabAr: 'كتان زيتوني وكريمي بغصن زيتون',
    hijabEn: 'Olive and cream linen with an olive sprig',
    extrasAr: 'براد موكا، شنطة جلد، نظارة تورتويز، غصن زيتون',
    extrasEn: 'A moka pot, a leather bag, tortoise glasses, an olive sprig',
    attireAr: 'قميص كتان إيطالي وبنطون زيتوني • فستان كتان زيتوني وكريمي',
    attireEn: 'An Italian linen shirt with olive trousers • an olive-and-cream linen dress',
  ),
  AtlasCountry(
    id: 'ind',
    person: 13,
    houseTitleAr: '«الهافيلي» الراجستاني — الهند',
    houseTitleEn: 'The Rajasthani haveli — India',
    marksAr: 'الجالوكا • الجالي • التشاتري',
    marksEn: 'Jharokha balconies • jali screens • chhatri dome',
    archAr: 'حجر رملي ذهبي منحوت بأقواس مفصصة ونوافذ جاروخا بارزة وشبكات جالي حجرية تفلت الضوء إلى ظلال هندسية ناعمة، وساحة تشوك متوسطة بنافورة ومراكن القطيفة.',
    archEn: 'Carved golden sandstone with cusped arches, jutting jharokha balconies and stone jali screens sifting the light into soft geometry; a chowk court at its middle with a fountain and velvet corners.',
    beardAr: 'دقن محددة + شنب ملكي ملتف',
    beardEn: 'A set beard, a royal curled moustache',
    hijabAr: 'حرير أصفر قتيفة وتيركواز بحدود ذهبية',
    hijabEn: 'Yellow velvet silk and turquoise bounded in gold',
    extrasAr: 'حلق جومكا، ختم خشبي، مصباح ديا، شارشوب حرير',
    extrasEn: 'Jhumka earrings, a wooden stamp, a diya lamp, a silk charshuf',
    attireAr: 'كورطة هندية مطرز بالذهبي مع شال • اناركالي هندي تيركواز وذهبي بدوباتا محتشمة',
    attireEn: 'A gold-embroidered kurta with a shawl • a teal-and-gold anarkali with a modest dupatta',
  ),
  AtlasCountry(
    id: 'mx',
    person: 14,
    houseTitleAr: 'الكاسا ببلاط «تالافيرا» — المكسيك',
    houseTitleEn: 'The casa with Talavera tile — Mexico',
    marksAr: 'بلاط تالافيرا • الفناء • الأرجوحة',
    marksEn: 'Talavera tile • the patio • the hammock',
    archAr: 'جدران تراكوتا وكريمي دافئة وأقواس حجرية مكسبة ببلاط تالافيرا المرسوم يدوياً بالأزرق والأصفر في المطبخ ودرجات السلّم والنافورة، تحيط بها شلالات المجنونة الوردية وأصص الصبّار.',
    archEn: 'Warm terracotta and cream walls, stone arches faced with hand-painted blue-and-yellow Talavera tile in the kitchen, on the stair and the fountain, among bougainvillea falls and cactus pots.',
    beardAr: 'لمسة أسفل الشفة + شنب تقليدي بارز',
    beardEn: 'A soul patch, a proud traditional moustache',
    hijabAr: 'قطن أزرق كوبالت وتيراكوتا بتدريز زهور',
    hijabEn: 'Cobalt cotton and terracotta stitched with flowers',
    extrasAr: 'شنطة سيرابي، وردة ماريجولد، مج خزفي، سوار خرز',
    extrasEn: 'A serape bag, a marigold, a clay mug, a bead bracelet',
    attireAr: 'قميص غوايابيرا مكسيكي بحزام منسوج • فستان مكسيكي مطرز بحجاب أزرق كوبالت',
    attireEn: 'A Mexican guayabera with a woven belt • an embroidered dress with a cobalt hijab',
  ),
];

/// The six attire plates and the four guide plates, in the atlas's own order,
/// with what each one holds.
const atlasPlates = [
  (asset: 'assets/atlas/attire_1.jpg', titleAr: 'الأزياء التقليدية — رجال (١)', titleEn: 'Traditional attire — men (1)', subAr: 'مصر • السعودية • سوريا • المغرب', subEn: 'Egypt • Saudi Arabia • Syria • Morocco'),
  (asset: 'assets/atlas/attire_2.jpg', titleAr: 'الأزياء التقليدية — رجال (٢)', titleEn: 'Traditional attire — men (2)', subAr: 'العراق • اليمن • فلسطين • السودان • تونس', subEn: 'Iraq • Yemen • Palestine • Sudan • Tunisia'),
  (asset: 'assets/atlas/attire_3.jpg', titleAr: 'الأزياء التقليدية — سيدات (١)', titleEn: 'Traditional attire — women (1)', subAr: 'مصر • السعودية • سوريا • المغرب', subEn: 'Egypt • Saudi Arabia • Syria • Morocco'),
  (asset: 'assets/atlas/attire_4.jpg', titleAr: 'الأزياء التقليدية — سيدات (٢)', titleEn: 'Traditional attire — women (2)', subAr: 'العراق • اليمن • فلسطين • السودان • تونس', subEn: 'Iraq • Yemen • Palestine • Sudan • Tunisia'),
  (asset: 'assets/atlas/attire_5.jpg', titleAr: 'الأزياء التقليدية العالمية — رجال', titleEn: 'Traditional attire of the world — men', subAr: 'اليابان • كوريا • تركيا • إيطاليا • الهند • المكسيك', subEn: 'Japan • Korea • Turkey • Italy • India • Mexico'),
  (asset: 'assets/atlas/attire_6.jpg', titleAr: 'الأزياء التقليدية العالمية — سيدات محتشمة', titleEn: 'Traditional attire of the world — modest women', subAr: 'اليابان • كوريا • تركيا • إيطاليا • الهند • المكسيك', subEn: 'Japan • Korea • Turkey • Italy • India • Mexico'),
  (asset: 'assets/atlas/guide_1.jpg', titleAr: 'دليل الدقن والحجاب والإكسسوارات (١)', titleEn: 'Beard, hijab and accessories guide (1)', subAr: 'مصر • السعودية • سوريا • المغرب', subEn: 'Egypt • Saudi Arabia • Syria • Morocco'),
  (asset: 'assets/atlas/guide_2.jpg', titleAr: 'دليل الدقن والحجاب والإكسسوارات (٢)', titleEn: 'Beard, hijab and accessories guide (2)', subAr: 'العراق • اليمن • فلسطين • السودان • تونس', subEn: 'Iraq • Yemen • Palestine • Sudan • Tunisia'),
  (asset: 'assets/atlas/guide_3.jpg', titleAr: 'دليل الدقن والحجاب والإكسسوارات (٣)', titleEn: 'Beard, hijab and accessories guide (3)', subAr: 'اليابان • كوريا • تركيا', subEn: 'Japan • Korea • Turkey'),
  (asset: 'assets/atlas/guide_4.jpg', titleAr: 'دليل الدقن والحجاب والإكسسوارات (٤)', titleEn: 'Beard, hijab and accessories guide (4)', subAr: 'إيطاليا • الهند • المكسيك', subEn: 'Italy • India • Mexico'),
];
