import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/models/app_models.dart';
import 'package:my_app/core/utils/course_subject.dart';
import 'package:my_app/widgets/app_widgets.dart';

/// كل دورات coursy.sy (كانون الأول 2026): العنوان بالعربية والإنجليزية، التصنيف، والمادة المتوقعة.
const _live = [
  ('كامل المواد - مكثفة الصف التاسع', 'All Subjects - 9th Grade Intensive', 'المرحلة الاعدادية', CourseSubject.all),
  (
    'كامل المواد - مكثفة بكالوريا أدبي',
    'All Subjects - Literary Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.all,
  ),
  (
    'كامل المواد - مكثفة بكالوريا علمي',
    'All Subjects - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.all,
  ),
  (
    'الديانة مع محمد خير السعدي - مكثفة الصف التاسع',
    'Religious Education with Mohammad Khair Al-Saadi - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.religion,
  ),
  (
    'اللغة الفرنسية مع عبد الوهاب كلاوي - مكثفة الصف التاسع',
    'French with Abdulwahab Kallawi - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.french,
  ),
  (
    'اللغة الفرنسية مع رامه مطر - مكثفة الصف التاسع',
    'French with Rama Matar - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.french,
  ),
  (
    'اللغة الإنكليزية مع عبد الرحمن شكو - مكثفة الصف التاسع',
    'English with Abdulrahman Shakko - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.english,
  ),
  (
    'الاجتماعيات مع ولاء صبره - مكثفة الصف التاسع',
    'Social Studies with Walaa Sabra - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.social,
  ),
  (
    'العلوم مع نبيل القسطي - مكثفة الصف التاسع',
    'Science with Nabil Al-Qasti - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.science,
  ),
  (
    'الفيزياء والكيمياء مع سنا عباس - مكثفة الصف التاسع',
    'Physics & Chemistry with Sana Abbas - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.physicsChemistry,
  ),
  (
    'الفيزياء والكيمياء مع إسراء عودة - مكثفة الصف التاسع',
    'Physics & Chemistry with Israa Odeh - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.physicsChemistry,
  ),
  (
    'الفيزياء والكيمياء مع علي بدوي - مكثفة الصف التاسع',
    'Physics & Chemistry with Ali Badawi - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.physicsChemistry,
  ),
  (
    'الرياضيات مع هلا الهمج - مكثفة الصف التاسع',
    'Mathematics with Hala Al-Hamaj - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.math,
  ),
  (
    'اللغة العربية مع عهد عمر - مكثفة الصف التاسع',
    'Arabic with Ahd Omar - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.arabic,
  ),
  (
    'اللغة العربية مع عمار مرزوق - مكثفة الصف التاسع',
    'Arabic with Ammar Marzouk - 9th Grade Intensive',
    'المرحلة الاعدادية',
    CourseSubject.arabic,
  ),
  (
    'الجغرافيا مع مناف حسن - مكثفة بكالوريا أدبي',
    'Geography with Manaf Hassan - Literary Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.geography,
  ),
  (
    'التاريخ مع سعد المحاميد - مكثفة بكالوريا أدبي',
    'History with Saad Al-Mahamid - Literary Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.history,
  ),
  (
    'الفلسفة مع محمد السعدي - مكثفة بكالوريا أدبي',
    'Philosophy with Mohammad Al-Saadi - Literary Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.philosophy,
  ),
  (
    'الديانة مع محمد خير السعدي - مكثفة بكالوريا علمي وأدبي',
    'Religious Education with Mohammad Khair Al-Saadi - Baccalaureate (Scientific & Literary) Intensive',
    'شهادة ثانوية',
    CourseSubject.religion,
  ),
  (
    'اللغة الفرنسية مع رامه مطر - مكثفة بكالوريا علمي وأدبي',
    'French with Rama Matar - Baccalaureate (Scientific & Literary) Intensive',
    'شهادة ثانوية',
    CourseSubject.french,
  ),
  (
    'اللغة الفرنسية مع عبد الوهاب كلاوي - مكثفة بكالوريا علمي وأدبي',
    'French with Abdulwahab Kallawi - Baccalaureate (Scientific & Literary) Intensive',
    'شهادة ثانوية',
    CourseSubject.french,
  ),
  (
    'اللغة الإنكليزية مع عبد الرحمن شكو - مكثفة بكالوريا علمي وأدبي',
    'English with Abdulrahman Shakko - Baccalaureate (Scientific & Literary) Intensive',
    'شهادة ثانوية',
    CourseSubject.english,
  ),
  (
    'اللغة الإنكليزية مع نور الدين الشاطر - مكثفة بكالوريا علمي وأدبي',
    'English with Nour Al-Din Al-Shater - Baccalaureate (Scientific & Literary) Intensive',
    'شهادة ثانوية',
    CourseSubject.english,
  ),
  (
    'اللغة الإنكليزية مع عبد الله سلطجي - مكثفة بكالوريا علمي وأدبي',
    'English with Abdullah Sultaji - Baccalaureate (Scientific & Literary) Intensive',
    'شهادة ثانوية',
    CourseSubject.english,
  ),
  (
    'اللغة الإنكليزية مع سامر محاحي - مكثفة بكالوريا علمي وأدبي',
    'English with Samer Mahahi - Baccalaureate (Scientific & Literary) Intensive',
    'شهادة ثانوية',
    CourseSubject.english,
  ),
  (
    'اللغة العربية مع طارق الصعيدي - مكثفة بكالوريا علمي وأدبي',
    'Arabic with Tarek Al-Saidi - Baccalaureate (Scientific & Literary) Intensive',
    'شهادة ثانوية',
    CourseSubject.arabic,
  ),
  (
    'اللغة العربية مع عمار مرزوق - مكثفة بكالوريا علمي وأدبي',
    'Arabic with Ammar Marzouk - Baccalaureate (Scientific & Literary) Intensive',
    'شهادة ثانوية',
    CourseSubject.arabic,
  ),
  (
    'العلوم مع نبيل القسطي - مكثفة بكالوريا علمي',
    'Science with Nabil Al-Qasti - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.science,
  ),
  (
    'العلوم مع ملهم علي - مكثفة بكالوريا علمي',
    'Science with Mulham Ali - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.science,
  ),
  (
    'الكيمياء مع قصي الجابي - مكثفة بكالوريا علمي',
    'Chemistry with Qusai Al-Jabi - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.chemistry,
  ),
  (
    'الكيمياء مع معتز اللبابيدي - مكثفة بكالوريا علمي',
    'Chemistry with Moataz Al-Lababidi - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.chemistry,
  ),
  (
    'الكيمياء مع أسامة حيدر - مكثفة بكالوريا علمي',
    'Chemistry with Osama Haidar - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.chemistry,
  ),
  (
    'الكيمياء مع مهند فريجة - مكثفة بكالوريا علمي',
    'Chemistry with Mohannad Freijeh - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.chemistry,
  ),
  (
    'الكيمياء مع أسامة الحصري - مكثفة بكالوريا علمي',
    'Chemistry with Osama Al-Hosari - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.chemistry,
  ),
  (
    'الفيزياء مع سنا عباس - مكثفة بكالوريا علمي',
    'Physics with Sana Abbas - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.physics,
  ),
  (
    'الفيزياء مع عبد الرحمن داوود - مكثفة بكالوريا علمي',
    'Physics with Abdulrahman Dawood - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.physics,
  ),
  (
    'الفيزياء مع علي بدوي - مكثفة بكالوريا علمي',
    'Physics with Ali Badawi - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.physics,
  ),
  (
    'الفيزياء مع قصي الجابي - مكثفة بكالوريا علمي',
    'Physics with Qusai Al-Jabi - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.physics,
  ),
  (
    'الرياضيات - مكثفة بكالوريا علمي',
    'Mathematics - Scientific Baccalaureate Intensive',
    'شهادة ثانوية',
    CourseSubject.math,
  ),
  (
    'دورة المتابعة الشاملة - المرحلة الاعدادية',
    'Comprehensive Follow-up Course - Preparatory Stage',
    'المرحلة الاعدادية',
    CourseSubject.all,
  ),
  ('دورة البكلوريا الشاملة - أدبي', 'Comprehensive Baccalaureate Course - Literary', 'شهادة ثانوية', CourseSubject.all),
  ('دورة البكلوريا الشاملة - علمي', 'Comprehensive Baccalaureate Course - Science', 'شهادة ثانوية', CourseSubject.all),
  (
    'جلسة الخميس - تقوية في الرياضيات للصف التاسع',
    'Thursday Session - Math Tutoring for 9th Grade',
    'الرياضيات',
    CourseSubject.math,
  ),
  (
    'الاحتمالات - دورة العطلة الانتصافية 2027',
    'Probability - Midyear Break Course 2027',
    'الرياضيات',
    CourseSubject.math,
  ),
  ('التكامل - دورة العطلة الانتصافية 2027', 'Integration - Midyear Break Course 2027', 'الرياضيات', CourseSubject.math),
  ('فيزياء بكالوريا - جلسة ترشيحي', 'Baccalaureate Physics - Nomination Exam Session', 'العلوم', CourseSubject.physics),
];

const _variants = <CourseSubject, List<String>>{
  CourseSubject.math: [
    'رياضيات',
    'الرِّياضيّات',
    'دورة الرياضيــات',
    'مكثفة بالرياضيات',
    'التفاضل والتكامل',
    'الأعداد العقدية',
    'النهايات والاشتقاق',
    'الهندسة الفراغية - بكالوريا',
    'المتتاليات',
    'Maths revision',
    'Algebra 1',
    'رياضيات باللغة الإنكليزية',
    'الرياضيات مع حل المسائل',
  ],
  CourseSubject.physics: [
    'فيزيا',
    'الفيزياء1',
    'جلسة امتحانية للفيزياء',
    'الفيزياء النووية',
    'PHYSICS',
    'دورة شاملة في الفيزياء',
  ],
  CourseSubject.chemistry: ['كيميا', 'والكيمياء العضوية', 'الكيمياء الحيوية', 'Organic Chemistry'],
  CourseSubject.physicsChemistry: [
    'فيزياء وكيمياء',
    'الكيمياء + الفيزياء',
    'الفيزياء مع الكيمياء',
    'Physics and Chemistry',
  ],
  CourseSubject.science: ['علم الأحياء', 'الأحياء', 'علوم عامة', 'الوراثة', 'Biology'],
  CourseSubject.arabic: ['عربي', 'لغة عربية', 'اللغه العربيه', 'قواعد اللغة العربية', 'النحو والإعراب', 'البلاغة'],
  CourseSubject.english: [
    'انكليزي',
    'اللغة الانجليزية',
    'إنجليزي للمبتدئين',
    'الإنغليزية',
    'IELTS Preparation',
    'توفل',
    'آيلتس',
    'محادثة إنكليزي',
    'الأدب الإنكليزي',
  ],
  CourseSubject.french: ['فرنسي', 'اللغه الفرنسيه', 'DELF B2', 'Français A1'],
  CourseSubject.german: ['الماني A1', 'اللغة الألمانية', 'المانية', 'Deutsch B1', 'German'],
  CourseSubject.languages: ['اللغة التركية', 'إسباني', 'العربية والإنكليزية', 'لغات', 'Turkish A1', 'دورة محادثة'],
  CourseSubject.religion: [
    'تربية إسلامية',
    'التربية الدينية المسيحية',
    'القرآن الكريم',
    'تجويد',
    'العلوم الشرعية',
    'ديانة',
    'Islamic Education',
  ],
  CourseSubject.history: ['تاريخ', 'التاريخ الحديث', 'History'],
  CourseSubject.geography: ['جغرافية', 'الجغرافيا', 'Geography'],
  CourseSubject.social: ['اجتماعيات', 'الدراسات الاجتماعية', 'التاريخ والجغرافيا', 'Social Studies'],
  CourseSubject.civics: ['التربية الوطنية', 'وطنية', 'القومية', 'Civics'],
  CourseSubject.philosophy: ['الفلسفة', 'علم النفس', 'فلسفة وعلم نفس', 'علم الاجتماع', 'Psychology'],
  CourseSubject.computer: [
    'المعلوماتية',
    'برمجة بايثون',
    'علوم الحاسوب',
    'الذكاء الاصطناعي',
    'هندسة البرمجيات',
    'تصميم المواقع',
    'ICDL',
    'Computer Science',
    'تطوير تطبيقات Flutter',
    'الأمن السيبراني',
  ],
  CourseSubject.design: ['تصميم جرافيك', 'فوتوشوب', 'UI/UX', 'مونتاج الفيديو', 'Graphic Design'],
  CourseSubject.business: ['محاسبة', 'إدارة الأعمال', 'التسويق الإلكتروني', 'Accounting', 'التواصل الاجتماعي'],
  CourseSubject.medicine: ['التمريض', 'الإسعافات الأولية', 'مصطلحات طبية', 'First Aid'],
  CourseSubject.engineering: ['أوتوكاد', 'الهندسة المدنية', 'AutoCAD'],
  CourseSubject.art: ['الرسم', 'تربية فنية', 'Drawing'],
  CourseSubject.music: ['موسيقا', 'الموسيقى', 'تعليم البيانو'],
  CourseSubject.sport: ['التربية الرياضية', 'السباحة', 'Fitness'],
  CourseSubject.skills: ['مهارات التواصل', 'تنمية بشرية', 'Leadership'],
  CourseSubject.all: [
    'جميع المواد',
    'كافة المواد للصف التاسع',
    'المواد العلمية',
    'دورة شاملة',
    'رياضيات وفيزياء وكيمياء وعلوم',
    'All subjects',
  ],
  // لا مادة في الاسم، أو كلمة تشبه مادة وليست هي.
  CourseSubject.general: [
    '',
    '   ',
    'مكثفة بكالوريا علمي',
    'مكثفة بكالوريا أدبي',
    'جلسة امتحانية',
    'دورة مع نور الدين العربي - صيفية',
    'نحو التفوق',
    'تبدأ بتاريخ 17/4',
    'تاريخ البدء 17 نيسان',
    'Start now',
    'Smart party',
    '🎓 2027',
  ],
};

void main() {
  test('every course on the site gets its subject', () {
    expect(_live, hasLength(46));
    for (final (ar, en, category, subject) in _live) {
      expect(
        courseSubjectOf(titleAr: ar, titleEn: en, category: category),
        subject,
        reason: ar,
      );
      expect(courseSubjectOf(titleAr: ar), subject, reason: 'Arabic title alone: $ar');
    }
  });

  for (final entry in _variants.entries) {
    test('spellings of ${entry.key.name}', () {
      for (final title in entry.value) {
        expect(
          courseSubjectOf(titleAr: title, titleEn: title),
          entry.key,
          reason: '"$title"',
        );
      }
    });
  }

  test('every subject has test spellings', () => expect(_variants.keys.toSet(), CourseSubject.values.toSet()));

  test('a teacher\'s name is not a subject', () {
    CourseSubject of(String t) => courseSubjectOf(titleAr: t);
    expect(of('الفيزياء مع نور الدين الشاطر - مكثفة بكالوريا علمي'), CourseSubject.physics);
    expect(of('الكيمياء مع فرنسي العربي'), CourseSubject.chemistry);
    expect(of('جلسة مع أحمد فيزياء'), CourseSubject.physics);
    expect(of('العربية مع الإنكليزية'), CourseSubject.languages);
    expect(of('جلسة مع الأستاذ أحمد في الرياضيات'), CourseSubject.math);
    expect(of('مع الأستاذ علوم الدين - اللغة العربية'), CourseSubject.arabic);
  });

  test('the category decides only when the title says nothing', () {
    expect(courseSubjectOf(titleAr: 'جلسة الخميس', category: 'الرياضيات'), CourseSubject.math);
    expect(courseSubjectOf(titleAr: 'فيزياء بكالوريا', category: 'العلوم'), CourseSubject.physics);
    expect(courseSubjectOf(titleAr: 'محادثة A2', category: 'اللغة الإنكليزية'), CourseSubject.english);
    expect(courseSubjectOf(titleAr: 'جلسة', titleEn: 'Chemistry session'), CourseSubject.chemistry);
    expect(courseSubjectOf(), CourseSubject.general);
  });

  test('the dark colour is readable as text on white, and white on it', () {
    for (final s in CourseSubject.values) {
      final contrast = 1.05 / (courseSubjectColors(s).dark.computeLuminance() + 0.05);
      expect(contrast, greaterThanOrEqualTo(4.5), reason: s.name);
    }
  });

  testWidgets('the small row card (search, institute, instructor) shows the subject, not the poster', (tester) async {
    final course = CourseModel.fromJson({
      'id': 1,
      'title_ar': 'كامل المواد - مكثفة الصف التاسع',
      'title_en': 'All Subjects - 9th Grade Intensive',
      'image': 'https://coursy.sy/storage/courses/sample.jpg',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CourseRowCard(course: course)),
      ),
    );
    expect(tester.widget<CourseSubjectTile>(find.byType(CourseSubjectTile)).subject, CourseSubject.all);
    expect(tester.widget<Icon>(find.byIcon(Icons.library_books_outlined)).color, CourseSubjectTile.gold);
    expect(find.byType(AppNetworkImage), findsNothing);
  });

  testWidgets('every subject tile draws at card size and in the page transition', (tester) async {
    for (final size in const [Size(84, 128), Size(84, 200), Size(360, 225)]) {
      for (final s in CourseSubject.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox.fromSize(
                size: size,
                child: CourseSubjectTile(subject: s),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: '${s.name} $size');
      }
    }
  });
}
