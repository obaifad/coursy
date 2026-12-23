/// مادة الدورة، تُعرف من اسمها — لكل مادة لون ورمز ثابتان في قوائم الدورات.
enum CourseSubject {
  all,
  math,
  physics,
  chemistry,
  physicsChemistry,
  science,
  arabic,
  english,
  french,
  german,
  languages,
  religion,
  history,
  geography,
  social,
  civics,
  philosophy,
  computer,
  design,
  business,
  medicine,
  engineering,
  art,
  music,
  sport,
  skills,
  general,
}

/// يعرف المادة من العنوان العربي ثم الإنجليزي ثم اسم التصنيف. الكلمات كاملة لا أجزاء منها («علمي» فرع لا
/// «علوم»)، واسم المدرّس بعد «مع» لا يُحسب («مع نور الدين» ليست ديانة). ما لا يُعرف = [CourseSubject.general].
CourseSubject courseSubjectOf({String? titleAr, String? titleEn, String? category}) {
  final key = '$titleAr\n$titleEn\n$category';
  final known = _cache[key];
  if (known != null) return known;
  if (_cache.length > 600) _cache.clear();
  return _cache[key] = _resolve([titleAr ?? '', titleEn ?? ''], category ?? '');
}

final Map<String, CourseSubject> _cache = {};

CourseSubject _resolve(List<String> titles, String category) {
  for (final title in titles) {
    final segments = _segments(title);
    final own = segments.map(_withoutTeacher).toList();
    final found = _find(own, _strong) ?? _find(own, _everything) ?? _findInNames(segments);
    if (found != null) return found;
  }
  final byCategory = _find(_segments(category), _strong);
  if (byCategory != null) return byCategory;
  for (final text in [...titles, category]) {
    final found = _find(_segments(text).map(_withoutTeacher).toList(), _weak);
    if (found != null) return found;
  }
  return CourseSubject.general;
}

/// آخر محاولة تشمل ما بعد «مع» («جلسة مع أحمد فيزياء»)، عدا اللغات: «العربي» و«تركي» أسماء عائلات.
CourseSubject? _findInNames(List<List<String>> segments) {
  final found = _find(segments, _strong);
  return _languageSubjects.contains(found) ? null : found;
}

const _languageSubjects = {
  CourseSubject.arabic,
  CourseSubject.english,
  CourseSubject.french,
  CourseSubject.german,
  CourseSubject.languages,
};

/// مادة واحدة = هي. «الفيزياء والكيمياء» لها شكلها، ولغتان = لغات، والتاريخ والجغرافيا = اجتماعيات، وثلاث
/// مواد فأكثر = كل المواد. غير ذلك: الأولى في العنوان.
CourseSubject? _find(List<List<String>> segments, Map<String, CourseSubject> words) {
  final found = <CourseSubject>{for (final s in segments) ..._matches(s, words)};
  if (found.isEmpty) return null;
  if (found.length == 1) return found.first;
  if (found.contains(CourseSubject.all)) return CourseSubject.all;
  if (found.every(_languageSubjects.contains)) return CourseSubject.languages;
  if (found.every(const {CourseSubject.physics, CourseSubject.chemistry, CourseSubject.physicsChemistry}.contains)) {
    return CourseSubject.physicsChemistry;
  }
  if (found.every(
    const {CourseSubject.history, CourseSubject.geography, CourseSubject.social, CourseSubject.civics}.contains,
  )) {
    return CourseSubject.social;
  }
  return found.length >= 3 ? CourseSubject.all : found.first;
}

/// المواد بترتيب ورودها؛ العبارة الأطول أولاً («علوم الحاسوب» حاسوب لا علوم).
Iterable<CourseSubject> _matches(List<String> tokens, Map<String, CourseSubject> words) sync* {
  for (var i = 0; i < tokens.length;) {
    var used = 0;
    for (var length = 3; length >= 1 && used == 0; length--) {
      if (i + length > tokens.length) continue;
      final subject = _lookup(tokens.sublist(i, i + length), words);
      if (subject == null) continue;
      yield subject;
      used = length;
    }
    i += used == 0 ? 1 : used;
  }
}

CourseSubject? _lookup(List<String> tokens, Map<String, CourseSubject> words) {
  var phrases = _forms(tokens.first);
  for (final token in tokens.skip(1)) {
    final forms = _forms(token);
    phrases = [
      for (final p in phrases)
        for (final f in forms) '$p $f',
    ];
  }
  for (final phrase in phrases) {
    final subject = words[phrase];
    if (subject != null) return subject;
  }
  return null;
}

/// الكلمة كما هي، ثم بلا حرف عطف أو جر، ثم بلا «ال»: والفيزياء ← الفيزياء ← فيزياء.
List<String> _forms(String token) {
  final forms = <String>[token];
  void add(String form) {
    if (form.length >= 2 && !forms.contains(form)) forms.add(form);
  }

  if (token.length > 3 && 'وفبكل'.contains(token[0])) add(token.substring(1));
  if (token.startsWith('لل')) add(token.substring(2));
  if (token.startsWith('ولل')) add(token.substring(3));
  for (final form in [...forms]) {
    if (form.startsWith('ال')) add(form.substring(2));
  }
  return forms;
}

const _teacherMarks = {
  'مع',
  'الاستاذ',
  'للاستاذ',
  'الاستاذه',
  'المدرس',
  'المدرسه',
  'with',
  'by',
  'mr',
  'mrs',
  'ms',
  'dr',
};
const _teacherEnds = {'في', 'ماده', 'لماده', 'بماده', 'in', 'for'};

List<String> _withoutTeacher(List<String> tokens) {
  final kept = <String>[];
  var inName = false;
  for (var i = 0; i < tokens.length; i++) {
    final token = tokens[i];
    if (_teacherMarks.contains(token)) {
      // «الفيزياء مع الكيمياء»: بعدها مادة لا اسم.
      final mayBeSubject = (token == 'مع' || token == 'with') && i + 1 < tokens.length;
      final next = mayBeSubject ? tokens[i + 1] : '';
      final subject = next.isEmpty ? null : _lookup([next], _strong);
      // اللغة بصيغة المؤنث فقط («مع الإنكليزية»): «فرنسي» و«تركي» قد يكونان اسم المدرّس.
      inName = subject == null || (_languageSubjects.contains(subject) && !next.endsWith('ه'));
      continue;
    }
    if (_teacherEnds.contains(token)) inName = false;
    if (!inName) kept.add(token);
  }
  return kept;
}

final _separators = RegExp(r'[-–—−|:؛;،,/\\()\[\]{}«»"\n+&•·]+');
final _marks = RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u0640\u200C-\u200F\u202A-\u202E\u2066-\u2069]');
final _word = RegExp(r'\p{L}+', unicode: true);

/// «بتاريخ 17/4» موعد لا مادة التاريخ.
final _dateWords = RegExp(r'بتاريخ|تاريخ (البد|الانته|الدوره|التسجيل)\S*');

List<List<String>> _segments(String text) => [
  for (final part in text.split(_separators))
    [for (final m in _word.allMatches(_normalize(part).replaceAll(_dateWords, ' '))) m[0]!],
];

/// يوحّد أشكال الكتابة: الهمزات، ى/ي، ة/ه، والهمزة الأخيرة (فيزياء = فيزيا).
String _normalize(String text) => text
    .toLowerCase()
    .replaceAll(_marks, '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll(RegExp('[ىئی]'), 'ي')
    .replaceAll('ؤ', 'و')
    .replaceAll('ة', 'ه')
    .replaceAll('ک', 'ك')
    .replaceAll('گ', 'ك')
    .replaceAll('ء', '')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll('ç', 'c');

Map<String, CourseSubject> _index(Map<CourseSubject, String> lists) => {
  for (final entry in lists.entries)
    for (final word in entry.value.split(',')) _normalize(word).trim(): entry.key,
};

/// دورة لكل المواد، ما لم يُذكر معها اسم مادة («دورة شاملة في الفيزياء» فيزياء).
final _everything = _index({CourseSubject.all: 'شامل, شاملة, الشاملة, comprehensive, all in one'});

/// أسماء صريحة للمواد وفروعها.
final _strong = _index({
  CourseSubject.all:
      'المواد, كامل المواد, كل المواد, جميع المواد, كافة المواد, مواد علمية, مواد أدبية, '
      'all subjects, every subject, all materials',
  CourseSubject.math:
      'رياضيات, الرياضيات, رياضات, رياظيات, رياضيات عامة, جبر, تفاضل, تكامل, تكاملات, اشتقاق, مشتقات, المشتق, '
      'احتمال, احتمالات, متتاليات, متتالية, توابع, التابع الأسي, التابع اللوغاريتمي, لوغاريتم, لوغاريتمات, مثلثات, '
      'أعداد عقدية, الأعداد العقدية, عقدية, عقديه, مصفوفات, إحصاء, تحليل رياضي, تحليل توافقي, هندسة فراغية, '
      'هندسة تحليلية, هندسة مستوية, هندسة إقليدية, معادلات تفاضلية, حساب ذهني, حساب التفاضل, أباكوس, '
      'math, maths, mathematics, mathematical, algebra, calculus, geometry, trigonometry, probability, integration, '
      'integrals, derivatives, differentiation, statistics, logarithms, complex numbers, mental math, abacus',
  CourseSubject.physics:
      'فيزياء, فيزيا, فيزيائية, فيزيك, ميكانيك, ميكانيكا, ترموديناميك, كهرومغناطيسية, مغناطيسية, نواس, '
      'تحريك حراري, فيزياء نووية, فيزياء حيوية, physics, physic, mechanics, thermodynamics, electromagnetism, optics',
  CourseSubject.chemistry:
      'كيمياء, كيميا, كيميائية, كيمياء عضوية, كيمياء حيوية, عضوية, حموض, معايرة, '
      'chemistry, chemical, organic chemistry, biochemistry',
  CourseSubject.science:
      'علوم, علوم عامة, علوم طبيعية, علم الأحياء, علم أحياء, أحياء, بيولوجيا, بيولوجي, وراثة, علم الوراثة, تشريح, '
      'جيولوجيا, علم الأرض, علوم الأرض, الجهاز العصبي, علم النبات, علم الحيوان, '
      'science, sciences, biology, genetics, anatomy, geology, natural science, life science',
  CourseSubject.arabic:
      'عربي, عربية, لغة عربية, لغة عربيه, لغتي, أدب عربي, خط عربي, النحو, نحو وصرف, بلاغة, إعراب, إملاء, عروض الشعر, '
      'arabic, arabic language, arabic calligraphy',
  CourseSubject.english:
      'إنكليزي, إنكليزية, إنجليزي, إنجليزية, انغليزي, انغليزية, انقليزي, انقليزية, انجلش, انكلش, انكلش, آيلتس, ايلتس, '
      'أيلتس, توفل, تويفل, english, ielts, toefl, toeic, esl',
  CourseSubject.french: 'فرنسي, فرنسية, فرنساوي, french, francais, delf, dalf, tcf',
  CourseSubject.german: 'ألماني, الماني, ألمانية, المانية, german, deutsch, goethe, telc, testdaf, غوته, جوته',
  CourseSubject.languages:
      'لغات, تركي, تركية, تومر, إسباني, إسبانية, اسباني, روسي, روسية, إيطالي, إيطالية, كردي, كردية, فارسي, فارسية, '
      'صيني, صينية, ياباني, يابانية, كوري, كورية, هولندي, هولندية, سويدي, سويدية, سرياني, سريانية, آرامية, لاتيني, '
      'لاتينية, languages, turkish, tomer, spanish, russian, italian, kurdish, persian, chinese, japanese, korean, '
      'dutch, swedish, portuguese, syriac, latin',
  CourseSubject.religion:
      'ديانة, الديانة, ديانات, دينية, تربية دينية, تربية إسلامية, تربية مسيحية, إسلامية, مسيحية, شريعة, علوم شرعية, '
      'العلوم الشرعية, شرعية, قرآن, القرآن الكريم, علوم القرآن, تجويد, تلاوة, تحفيظ, فقه, عقيدة, سيرة نبوية, '
      'حديث شريف, الحديث النبوي, religion, religious, religious education, islamic, islamic education, christian, '
      'christian education, quran, koran, tajweed, sharia, theology',
  CourseSubject.history: 'تاريخ, تاريخية, history, historical',
  CourseSubject.geography: 'جغرافيا, جغرافية, جغرافي, جغرافيه, جغرافياً, geography, gis',
  CourseSubject.social:
      'اجتماعيات, دراسات اجتماعية, مواد اجتماعية, علوم اجتماعية, علوم إنسانية, social studies, social sciences, '
      'social science, humanities',
  CourseSubject.civics:
      'وطنية, تربية وطنية, قومية, تربية قومية, تربية مدنية, علوم سياسية, civics, civic education, national education, '
      'political science',
  CourseSubject.philosophy:
      'فلسفة, فلسفه, علم النفس, علم نفس, علم الاجتماع, علم اجتماع, علم المنطق, فلسفة وعلم نفس, '
      'philosophy, psychology, sociology',
  CourseSubject.computer:
      'معلوماتية, حاسوب, حاسب, حاسب آلي, الحاسب الآلي, كمبيوتر, كومبيوتر, كمبيوترات, برمجة, برمجيات, برمجه, خوارزميات, '
      'تقنية المعلومات, تقانة المعلومات, تكنولوجيا المعلومات, ذكاء اصطناعي, الذكاء الاصطناعي, ذكاء صنعي, '
      'الذكاء الصنعي, أمن سيبراني, الأمن السيبراني, أمن المعلومات, قواعد البيانات, قواعد بيانات, تحليل البيانات, '
      'تحليل بيانات, علم البيانات, علوم الحاسوب, هندسة المعلوماتية, هندسة معلوماتية, هندسة البرمجيات, هندسة برمجيات, '
      'تطوير المواقع, تطوير مواقع, تطوير الويب, تطوير ويب, تصميم المواقع, تصميم مواقع, تطبيقات الموبايل, '
      'روبوت, روبوتيك, روبوتات, بايثون, جافا, جافاسكريبت, فلاتر, لارافيل, إكسل, اكسل, أوفيس, اوفيس, ووردبريس, '
      'computer, computers, computer science, informatics, programming, coding, software, software engineering, ict, '
      'icdl, python, java, javascript, typescript, php, laravel, flutter, dart, sql, excel, microsoft office, '
      'web development, web design, app development, data science, data analysis, databases, machine learning, '
      'artificial intelligence, ai, cybersecurity, cyber security, networking, robotics, wordpress, scratch',
  CourseSubject.design:
      'تصميم, تصاميم, غرافيك, جرافيك, كرافيك, غرافيكس, فوتوشوب, إليستريتور, اليستريتور, مونتاج, تصوير, '
      'تصوير فوتوغرافي, موشن غرافيك, موشن جرافيك, تصميم داخلي, تصميم أزياء, '
      'design, graphic, graphics, graphic design, photoshop, illustrator, figma, ui, ux, photography, video editing, '
      'motion graphics, interior design, fashion design',
  CourseSubject.business:
      'محاسبة, محاسبه, إدارة, إدارة أعمال, إدارة الأعمال, أعمال, ريادة, ريادة الأعمال, تسويق, تسويق رقمي, '
      'تسويق إلكتروني, تسويق الكتروني, التواصل الاجتماعي, اقتصاد, تجارة, تجارة إلكترونية, مالية, علوم مالية, '
      'موارد بشرية, الموارد البشرية, مبيعات, سكرتارية, business, accounting, management, marketing, economics, finance, '
      'entrepreneurship, sales, hr, human resources, social media, e commerce, ecommerce',
  CourseSubject.medicine:
      'طب, الطب, طبي, طبية, طب بشري, طب أسنان, أسنان, تمريض, صيدلة, إسعاف, إسعافات, إسعافات أولية, مصطلحات طبية, '
      'علوم طبية, علوم صحية, تحاليل مخبرية, تغذية, medicine, medical, medical science, nursing, pharmacy, dentistry, '
      'dental, first aid, nutrition, health science',
  CourseSubject.engineering:
      'هندسة, الهندسة, هندسه, هندسة مدنية, هندسة معمارية, هندسة كهربائية, هندسة ميكانيكية, عمارة, معماري, معمارية, '
      'أوتوكاد, اوتوكاد, ريفيت, إلكترونيات, الكترونيات, رسم هندسي, رسم صناعي, '
      'engineering, civil engineering, mechanical engineering, electrical engineering, architecture, architectural, '
      'autocad, revit, solidworks, electronics',
  CourseSubject.art:
      'رسم, الرسم, فنون, فنون جميلة, تربية فنية, أشغال يدوية, نحت, خياطة, art, arts, fine arts, drawing, painting, '
      'crafts, sculpture, sewing',
  CourseSubject.music:
      'موسيقا, موسيقى, موسيقية, تربية موسيقية, عزف, بيانو, غيتار, جيتار, كمان, آلة العود, صولفيج, غناء, '
      'music, piano, guitar, violin, singing',
  CourseSubject.sport:
      'تربية رياضية, تربية بدنية, لياقة, لياقة بدنية, سباحة, كرة القدم, كرة السلة, كاراتيه, شطرنج, يوغا, '
      'sport, sports, fitness, football, basketball, swimming, karate, chess, yoga, physical education',
});

/// كلمات قد تعني غير المادة: لا تُستعمل إلا حين لا يكفي العنوان ولا التصنيف.
final _weak = _index({
  CourseSubject.math: 'حساب, معادلات, نهايات, أشعة, أعداد, كسور, math olympiad, equations, limits, numbers',
  CourseSubject.physics: 'كهرباء, أمواج, اهتزازات, ضوء, نووية, تحريك, electricity, waves, motion',
  CourseSubject.chemistry: 'غازات, تفاعلات, محاليل, gases, reactions',
  CourseSubject.science: 'نبات, حيوان, بيئة, خلية, environment, cells',
  CourseSubject.arabic: 'نصوص, تعبير, شعر, أدب, قراءة, صرف',
  CourseSubject.languages:
      'لغة, محادثة, ترجمة, قواعد, language, conversation, translation, grammar, vocabulary, speaking',
  CourseSubject.geography: 'خرائط, maps',
  CourseSubject.philosophy: 'منطق, أخلاق, logic, ethics',
  CourseSubject.computer: 'شبكات, تقنية, تكنولوجيا, تقانة, مواقع, تطبيقات, networks, technology, web, data',
  CourseSubject.design: 'ديكور, أزياء, تجميل, مكياج, decoration, makeup',
  CourseSubject.business: 'مشاريع, قانون, projects, law',
  CourseSubject.engineering: 'صيانة, طاقة شمسية, maintenance',
  CourseSubject.art: 'فن, خط, calligraphy',
  CourseSubject.sport: 'رياضة, رياضي, رياضية',
  CourseSubject.skills:
      'مهارات, تنمية بشرية, تطوير الذات, قيادة, إلقاء, خطابة, تواصل, تدريب مدربين, إعداد مدربين, تنظيم الوقت, '
      'skills, soft skills, leadership, public speaking, communication, tot, self development',
  CourseSubject.all: 'مواد, تاسع شامل, subjects, materials',
});
