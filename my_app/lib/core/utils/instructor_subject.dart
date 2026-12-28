import 'package:get/get.dart';

import '../models/app_models.dart';
import 'course_subject.dart';

/// مادة الأستاذ ولقبه بها — لصفحته وبطاقته في الرئيسية.
extension InstructorSubject on InstructorModel {
  /// لونها ورمزها هما لون بطاقات الدورات ورمزها نفسه (`courseSubjectColors`).
  CourseSubject get subject =>
      courseSubjectOf(titleAr: specializationAr ?? specialization, titleEn: specializationEn, category: null);

  /// «أستاذ الفيزياء» أو «أستاذة الفيزياء»؛ والمادة وحدها حين لا نعرف الجنس، و null بلا تخصص.
  String? get subjectTitle {
    final label = specializationLabel;
    if (label == null) return null;
    // اختصاص مكتوب «مدرّس اللغة العربية»: يبقى كما هو، لا «أستاذ مدرّس…».
    if (_alreadyTitled.hasMatch(label)) return label;
    final key = switch (gender) {
      'male' => 'instructor_of_subject_male',
      'female' => 'instructor_of_subject_female',
      _ => null,
    };
    return key == null ? label : key.trParams({'subject': label});
  }

  static final RegExp _alreadyTitled = RegExp(
    r'^(ال)?([أا]ستاذ|مدر[ّ]?[سب]|معل[ّ]?م)|\b(teacher|instructor|tutor)\b',
    caseSensitive: false,
  );
}
