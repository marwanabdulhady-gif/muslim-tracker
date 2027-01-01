export type HeadKind = 'taqiya' | 'fez' | 'turban' | 'shemagh' | 'gat' | 'sidara' | 'none' | 'hijab';
export type Look = {
  g: 'm' | 'f';
  skin: string;
  hair?: string;
  beard?: 'none' | 'full' | 'goatee' | 'stubble';
  beardC?: string;
  stache?: boolean;
  head: HeadKind;
  headC: string;
  headPat?: 'plain' | 'check' | 'floral' | 'gold' | 'big' | 'lace';
  under?: string;
  robe: 'thobe' | 'dress' | 'skirt' | 'izar' | 'sirwal' | 'trousers';
  c: string;
  c2?: string; // gradient hem, or colour of the lower garment
  emb?: { placket?: string; band?: string; chest?: string; chest2?: string; sides?: string; hem?: string; hem2?: string; motif?: string; motifKind?: 'flower' | 'paisley' | 'dot' | 'vine'; front?: string };
  over?: { k: 'vest' | 'jacket' | 'coat' | 'cape'; c: string; trim?: string };
  sash?: string;
  obi?: string;
  shawl?: string;
  drape?: string;
  hood?: boolean;
  shoe: 'slip' | 'sandal' | 'babouche' | 'geta';
  shoeC: string;
  extra?: 'pin' | 'bow' | 'olive' | 'coins' | 'flowers';
};

export type Country = {
  id: string;
  name: string;
  house: string;
  arab: boolean;
  fact: string;
  hi: [string, string]; // greeting in Arabic letters, original spelling
  pose: 'heart' | 'wave' | 'bow' | 'namaste' | 'open';
  m: Look;
  f: Look;
  wear: [string, string]; // names of the clothes, man and woman
};

const SK = { l: '#f4cfae', m: '#e6b084', t: '#d9a06f', b: '#b47a50', d: '#8d5c3e' };

export const countries: Country[] = [
  {
    id: 'egypt', name: 'مصر', house: 'البيت الريفي', arab: true,
    fact: 'حيطانه طوب لبن، بتفضل باردة في الصيف ودافية في الشتا.',
    hi: ['أهلًا وسهلًا، نوّرت!', ''], pose: 'heart',
    m: { g: 'm', skin: SK.t, hair: '#3a2a22', stache: true, beard: 'none', head: 'taqiya', headC: '#f7efdf', headPat: 'lace', robe: 'thobe', c: '#e9dabb', emb: { placket: '#a98a5f' }, shoe: 'slip', shoeC: '#8f5733' },
    f: { g: 'f', skin: SK.t, head: 'hijab', headC: '#c4724b', headPat: 'floral', under: '#f7e8d2', robe: 'dress', c: '#f5e2c4', emb: { placket: '#c0714c', hem: '#c67a52', hem2: '#f5e2c4' }, sash: '#e3c49c', shoe: 'slip', shoeC: '#a5603c' },
    wear: ['جلابية وطاقية مشغولة', 'جلابية مطرّزة وطرحة مشجّرة'],
  },
  {
    id: 'saudi', name: 'السعودية', house: 'البيت النجدي', arab: true,
    fact: 'طين سميك وشرفات مثلثة على السطح، والمجلس قلب البيت.',
    hi: ['يا هلا والله، حيّاك!', ''], pose: 'heart',
    m: { g: 'm', skin: SK.t, hair: '#2e2420', stache: true, beard: 'full', head: 'shemagh', headC: '#c03a3f', headPat: 'check', robe: 'thobe', c: '#fbf7ee', emb: { placket: '#cfc6b4' }, shoe: 'sandal', shoeC: '#7d4a2c' },
    f: { g: 'f', skin: SK.t, head: 'hijab', headC: '#45403d', under: '#2e2a28', robe: 'dress', c: '#ead7b2', over: { k: 'coat', c: '#3f3a37', trim: '#d2a24a' }, shoe: 'slip', shoeC: '#3a322e' },
    wear: ['ثوب وشماغ وعقال', 'عباية بتطريز ذهبي'],
  },
  {
    id: 'syria', name: 'سوريا', house: 'البيت الدمشقي', arab: true,
    fact: 'من برّه حيطة ساكتة، ومن جوّه فناء فيه بحرة ونارنج وياسمين.',
    hi: ['أهلين وسهلين، تفضّل!', ''], pose: 'heart',
    m: { g: 'm', skin: SK.m, hair: '#33261f', stache: true, beard: 'full', head: 'turban', headC: '#efdcae', headPat: 'gold', robe: 'sirwal', c: '#f0e3c8', c2: '#eadcc0', over: { k: 'vest', c: '#403a37', trim: '#8c7a62' }, sash: '#a8764c', shoe: 'slip', shoeC: '#7a4528' },
    f: { g: 'f', skin: SK.m, head: 'hijab', headC: '#dda7ad', under: '#f6ece2', robe: 'dress', c: '#945a6e', emb: { front: '#cf98a0', motif: '#ad7488', motifKind: 'vine', hem: '#b98291', hem2: '#f3dcd8' }, shoe: 'slip', shoeC: '#5c332c' },
    wear: ['شروال وصدرية وعمّة', 'قفطان دمشقي منقوش'],
  },
  {
    id: 'morocco', name: 'المغرب', house: 'الرياض المغربي', arab: true,
    fact: 'الأوض كلها باصّة على رياض جوّه البيت: زليج ونافورة وخضرة.',
    hi: ['مرحبا بيك، تفضّل أتاي!', ''], pose: 'heart',
    m: { g: 'm', skin: SK.m, hair: '#2e2420', stache: true, beard: 'goatee', head: 'fez', headC: '#842738', robe: 'thobe', c: '#e3ba70', emb: { band: '#b98437' }, hood: true, shoe: 'babouche', shoeC: '#e6bb4a' },
    f: { g: 'f', skin: SK.m, head: 'hijab', headC: '#e5b84c', under: '#2f7a55', robe: 'dress', c: '#33805b', emb: { band: '#dcae4b', hem: '#2a6a4b', hem2: '#dcae4b' }, sash: '#dcae4b', shoe: 'babouche', shoeC: '#e6bb4a' },
    wear: ['جلّابة بقُب وطربوش', 'قفطان أخضر ومضمّة ذهبية'],
  },
  {
    id: 'iraq', name: 'العراق', house: 'البيت البغدادي', arab: true,
    fact: 'الشناشيل بتدخّل الهوا وتحفظ الخصوصية، والسرداب ملجأ من حر الصيف.',
    hi: ['هلا بيك، شلونك؟', ''], pose: 'heart',
    m: { g: 'm', skin: SK.m, hair: '#33261f', stache: true, beard: 'none', head: 'sidara', headC: '#e3d0a6', headPat: 'lace', robe: 'thobe', c: '#dfcfb0', emb: { placket: '#a08a68' }, over: { k: 'jacket', c: '#75513a', trim: '#573a28' }, shoe: 'sandal', shoeC: '#7d4a2c' },
    f: { g: 'f', skin: SK.m, head: 'hijab', headC: '#2f4a70', under: '#54a5aa', robe: 'dress', c: '#304266', emb: { chest: '#3f8f98', chest2: '#a7dcd8', sides: '#4b9ca4' }, shoe: 'slip', shoeC: '#2b3c5f' },
    wear: ['دشداشة وسترة وعرقجين', 'ثوب كحلي بتطريز فيروزي'],
  },
  {
    id: 'yemen', name: 'اليمن', house: 'البيت الصنعاني', arab: true,
    fact: 'برج من حجر وطوب محروق، وشبابيك القمرية بتلوّن نور الشمس.',
    hi: ['حيّاكم الله، ارحبوا!', ''], pose: 'heart',
    m: { g: 'm', skin: SK.t, hair: '#2e2420', stache: true, beard: 'full', head: 'turban', headC: '#dcc79e', headPat: 'gold', robe: 'izar', c: '#f0e4ca', c2: '#e2cda4', emb: { placket: '#a98a5f', hem: '#a5673f', hem2: '#f0dcb6' }, sash: '#b58550', shawl: '#cfa873', shoe: 'sandal', shoeC: '#6e4226' },
    f: { g: 'f', skin: SK.m, head: 'hijab', headC: '#8f3340', headPat: 'gold', under: '#3a2622', robe: 'dress', c: '#913447', emb: { chest: '#c9953c', chest2: '#f2d486', hem: '#d3a044', hem2: '#8f2f40', motif: '#a9485a', motifKind: 'dot' }, extra: 'coins', shoe: 'slip', shoeC: '#4a2a26' },
    wear: ['معوز وشال وعمامة', 'ثوب صنعاني وعصبة بعملات'],
  },
  {
    id: 'palestine', name: 'فلسطين', house: 'البيت الحجري', arab: true,
    fact: 'عقود وقباب من الحجر، ومصطبة مبنية جوّه الحيطة نفسها.',
    hi: ['يا هلا، البيت بيتك!', ''], pose: 'heart',
    m: { g: 'm', skin: SK.m, hair: '#6b6460', stache: true, beard: 'full', beardC: '#8f8983', head: 'shemagh', headC: '#35312f', headPat: 'check', robe: 'thobe', c: '#ecdfc4', over: { k: 'vest', c: '#3d3835', trim: '#c9a35c' }, sash: '#b08a5f', shoe: 'slip', shoeC: '#35302d' },
    f: { g: 'f', skin: SK.m, head: 'hijab', headC: '#f0e5cb', under: '#b93c36', robe: 'dress', c: '#36302f', emb: { chest: '#b23a35', chest2: '#f0c9a4', sides: '#b93c36', hem: '#b23a35', hem2: '#f3d3a8' }, sash: '#b93c36', shoe: 'slip', shoeC: '#35302d' },
    wear: ['قمباز وكوفية', 'ثوب فلّاحي بالتطريز'],
  },
  {
    id: 'sudan', name: 'السودان', house: 'البيت الطيني', arab: true,
    fact: 'حوش واسع وراكوبة للضل، والجَبَنة دايمًا حاضرة للضيف.',
    hi: ['مرحب حبابك عشرة!', ''], pose: 'open',
    m: { g: 'm', skin: SK.d, hair: '#2a201c', stache: true, beard: 'full', head: 'turban', headC: '#fbf8f0', robe: 'thobe', c: '#fbf8f0', emb: { placket: '#d6cfbf' }, shawl: '#eee0bd', shoe: 'slip', shoeC: '#8f5f3c' },
    f: { g: 'f', skin: SK.d, head: 'hijab', headC: '#e4e4c6', under: '#b4c39a', robe: 'dress', c: '#bccaa4', over: { k: 'cape', c: '#f3e8cb', trim: '#c5cfa5' }, shoe: 'sandal', shoeC: '#7a4528' },
    wear: ['جلابية بيضا وعمّة كبيرة', 'توب سوداني'],
  },
  {
    id: 'tunisia', name: 'تونس', house: 'سيدي بو سعيد', arab: true,
    fact: 'جير أبيض وأبواب زرقا مسمّرة، والجهنمية طالعة على الحيطة.',
    hi: ['عسلامة، مرحبا بيك!', ''], pose: 'wave',
    m: { g: 'm', skin: SK.m, hair: '#33261f', stache: true, beard: 'none', head: 'fez', headC: '#b93633', robe: 'sirwal', c: '#faf5ea', c2: '#efe0ba', over: { k: 'vest', c: '#b43b37', trim: '#dcae4b' }, sash: '#c0473f', shoe: 'babouche', shoeC: '#e3b04a' },
    f: { g: 'f', skin: SK.m, head: 'hijab', headC: '#f6f6f2', under: '#6f9dcb', robe: 'dress', c: '#f7f6f0', emb: { chest: '#6c9ccd', chest2: '#eaf2f8', sides: '#6c9ccd', hem: '#7fabd6', hem2: '#f7f6f0' }, shoe: 'slip', shoeC: '#eee3cd' },
    wear: ['جبّة قصيرة وشاشية', 'ثوب أبيض بتطريز أزرق'],
  },
  {
    id: 'japan', name: 'اليابان', house: 'بيت الماتشيا', arab: false,
    fact: 'خشب ضيّق وطويل، تاتامي وشوجي، وجنينة صغيرة في النص.',
    hi: ['كونيتشيوا', 'こんにちは'], pose: 'bow',
    m: { g: 'm', skin: SK.l, hair: '#2b2524', beard: 'none', head: 'none', headC: '#2b2524', robe: 'thobe', c: '#48658e', c2: '#3c5680', emb: { front: '#5a78a3' }, over: { k: 'jacket', c: '#374a70', trim: '#2b3a5a' }, sash: '#e8d6a8', shoe: 'geta', shoeC: '#b88a55' },
    f: { g: 'f', skin: SK.l, head: 'hijab', headC: '#f5efe7', under: '#4a5a8c', robe: 'dress', c: '#657bb2', c2: '#eef0f0', obi: '#efcab6', emb: { front: '#7488bb' }, extra: 'pin', shoe: 'geta', shoeC: '#6b4a34' },
    wear: ['كيمونو وهاوري', 'كيمونو بحزام أوبي'],
  },
  {
    id: 'korea', name: 'كوريا', house: 'بيت الهانوك', arab: false,
    fact: 'الأوندول بيدفّي الأرض في الشتا، ومارو الخشب بيهوّي في الصيف.',
    hi: ['أنيونغ هاسيو', '안녕하세요'], pose: 'bow',
    m: { g: 'm', skin: SK.l, hair: '#2b2524', beard: 'stubble', head: 'gat', headC: '#35302e', robe: 'sirwal', c: '#f2e4c2', c2: '#e6dac2', over: { k: 'coat', c: '#beb4ad', trim: '#8f8580' }, sash: '#8f8580', shoe: 'slip', shoeC: '#35302d' },
    f: { g: 'f', skin: SK.l, head: 'hijab', headC: '#f5c3a8', under: '#fbe6d6', robe: 'skirt', c: '#f4b5a6', c2: '#acd0ad', emb: {}, sash: '#ee9a8c', extra: 'bow', shoe: 'slip', shoeC: '#e9e0cf' },
    wear: ['دوروماغي وقبعة غات', 'هانبوك وردي وأخضر'],
  },
  {
    id: 'turkey', name: 'تركيا', house: 'الكوناك العثماني', arab: false,
    fact: 'الأرضي حجر، والدور اللي فوق خشب بارز على الشارع.',
    hi: ['مرحبا، هوش غلدينيز', 'Hoş geldiniz'], pose: 'heart',
    m: { g: 'm', skin: SK.m, hair: '#33261f', stache: true, beard: 'full', head: 'fez', headC: '#b93633', robe: 'sirwal', c: '#faf3e2', c2: '#3d3835', over: { k: 'vest', c: '#b43b37', trim: '#dcae4b' }, sash: '#ecd6a0', shoe: 'slip', shoeC: '#8f4a2c' },
    f: { g: 'f', skin: SK.m, head: 'hijab', headC: '#b43d42', under: '#f4e2c4', robe: 'dress', c: '#f4e5c6', over: { k: 'coat', c: '#97303c', trim: '#dcae4b' }, extra: 'flowers', shoe: 'slip', shoeC: '#8f4a2c' },
    wear: ['شلوار وصدرية وطربوش', 'قفطان عثماني'],
  },
  {
    id: 'italy', name: 'إيطاليا', house: 'توسكانا', arab: false,
    fact: 'بيت مزرعة من الحجر بسقف قرميد، والحياة كلها حوالين المدفأة.',
    hi: ['تشاو، بنفينوتو!', 'Ciao, benvenuto!'], pose: 'wave',
    m: { g: 'm', skin: SK.l, hair: '#744b2c', beard: 'stubble', beardC: '#b98a63', head: 'none', headC: '#744b2c', robe: 'trousers', c: '#f5e9d0', c2: '#808752', emb: { placket: '#cdbb95' }, sash: '#7d4a2a', shoe: 'slip', shoeC: '#8a4a2a' },
    f: { g: 'f', skin: SK.l, head: 'hijab', headC: '#909d58', under: '#f4ead2', robe: 'dress', c: '#f1e5ca', emb: { placket: '#cdbb95' }, sash: '#e0cfa6', extra: 'olive', shoe: 'slip', shoeC: '#b06a3c' },
    wear: ['قميص كتّان وبنطلون زيتي', 'فستان كتّان وطرحة زيتوني'],
  },
  {
    id: 'india', name: 'الهند', house: 'الهافيلي', arab: false,
    fact: 'حجر رملي منقوش حوالين فناء، وقبة صغيرة اسمها تشاتري فوق السطح.',
    hi: ['ناماستيه', 'नमस्ते'], pose: 'namaste',
    m: { g: 'm', skin: SK.b, hair: '#2a201c', stache: true, beard: 'full', head: 'taqiya', headC: '#efdcae', headPat: 'lace', robe: 'thobe', c: '#ead09a', emb: { placket: '#b98a45', motif: '#dcbb78', motifKind: 'paisley' }, shawl: '#86a683', shoe: 'babouche', shoeC: '#d6a24a' },
    f: { g: 'f', skin: SK.b, head: 'hijab', headC: '#eeae42', under: '#3a2622', robe: 'dress', c: '#238383', emb: { motif: '#d9b056', motifKind: 'paisley', hem: '#1b6a6c', hem2: '#e5b954' }, drape: '#eeae42', shoe: 'babouche', shoeC: '#d6a24a' },
    wear: ['شيرواني وشال منقوش', 'لهنغا ودوباتا برتقالي'],
  },
  {
    id: 'mexico', name: 'المكسيك', house: 'كاسا تالافيرا', arab: false,
    fact: 'حيطان ترابية دافية، وبلاط تالافيرا ملوّن، وفناء بنافورة.',
    hi: ['أولا، بينفينيدو!', '¡Hola, bienvenido!'], pose: 'open',
    m: { g: 'm', skin: SK.t, hair: '#2a201c', stache: true, beard: 'none', head: 'none', headC: '#2a201c', robe: 'trousers', c: '#faf4e6', c2: '#704a33', emb: { placket: '#d0c4aa' }, sash: '#c4573c', shoe: 'slip', shoeC: '#7a4528' },
    f: { g: 'f', skin: SK.t, head: 'hijab', headC: '#4364ac', headPat: 'big', under: '#2e2420', robe: 'skirt', c: '#f8ecd2', c2: '#f6e6c8', emb: { chest: '#d9603f', chest2: '#4f8a5f', hem: '#d9603f', hem2: '#f6e6c8' }, sash: '#d9603f', shoe: 'slip', shoeC: '#8f5733' },
    wear: ['غوايابيرا وحزام سيرابي', 'بلوزة مطرّزة وتنّورة بورد'],
  },
];

export const byId = (id: string) => countries.find((c) => c.id === id)!;
export const ar = (n: number | string) => String(n).replace(/\d/g, (d) => '٠١٢٣٤٥٦٧٨٩'[+d]);

/** the guide pair from the "dress the guide" screens */
export const guideM: Look = {
  g: 'm', skin: SK.t, hair: '#2e2420', stache: true, beard: 'full', head: 'taqiya', headC: '#f7efdf', headPat: 'lace',
  robe: 'thobe', c: '#f8f2e4', emb: { placket: '#b9a888' }, shoe: 'sandal', shoeC: '#6e4a30',
};
export const guideF: Look = {
  g: 'f', skin: SK.m, head: 'hijab', headC: '#f4ead2', under: '#f4ead2', robe: 'dress', c: '#a63c39',
  emb: { chest: '#a63c39', chest2: '#f2c9a0', hem: '#a63c39', hem2: '#f0c49a' }, shoe: 'slip', shoeC: '#f3ead6',
};
