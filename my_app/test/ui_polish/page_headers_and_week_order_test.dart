import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/models/app_models.dart';

void main() {
  test('weekdays run Saturday to Friday, then by time; unknown days stay last', () {
    ScheduleModel s(int id, String day, String from) =>
        ScheduleModel(id: id, dayOfWeek: day, startTime: from, endTime: '20:00');
    // كما يرسلها السيرفر: الأحدث إضافةً أولاً.
    final sorted = ScheduleModel.inWeekOrder([
      s(9, 'someday', '08:00'),
      s(5, 'Tuesday', '12:00'),
      s(4, 'sunday', '16:00'),
      s(6, 'sunday', '09:00'),
      s(3, 'saturday', '12:00'),
      s(2, 'thursday', '12:00'),
      s(1, 'wednesday', '12:00'),
      s(7, 'friday', '12:00'),
    ]);
    expect(sorted.map((x) => x.id), [3, 6, 4, 5, 1, 2, 7, 9]);
  });
}
