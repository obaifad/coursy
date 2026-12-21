import 'package:dio/dio.dart' show CancelToken;
import 'package:get/get.dart';

/// جيل عالمي يُزاد عند تغيير اللغة — أي استجابة من جيل أقدم تُتجاهَل.
class LocaleRequestGuard extends GetxService {
  int _generation = 0;

  int get generation => _generation;

  int capture() => _generation;

  int bump() => ++_generation;

  bool isCurrent(int id) => id == _generation;
}

/// جلسة تحميل واحدة: تسلسل محلي + جيل اللغة عند البدء.
class LoadSession {
  const LoadSession({required this.localeGeneration, required this.loadSeq, this.key = defaultKey, this.cancelToken});

  static const defaultKey = 'default';

  final int localeGeneration;
  final int loadSeq;

  /// نوع التحميل (القائمة الرئيسية، الفلاتر...) — لكل نوع تسلسل مستقل.
  final String key;

  /// يُمرَّر لطلب الشبكة: يُلغى حين تبدأ جلسة أحدث لنفس [key] (تبديل فلتر/ترتيب بسرعة) أو يُغلق الـ controller،
  /// فلا يحجز الطلب القديم مكاناً في [RequestLimiter] ولا يكمل الخادم تنفيذه. نتيجته كانت تُهمل أصلاً.
  final CancelToken? cancelToken;
}

/// Mixin للـ controllers: فقط آخر طلب (ومن نفس جيل اللغة) يُطبَّق على الـ UI.
///
/// التسلسل منفصل لكل [LoadSession.key]: تحميل الفلاتر (تصنيفات/مدن) لا يُبطل تحميل
/// القائمة والعكس — التسلسل المشترك كان يرمي الفلاتر عند أول فتح للشاشة.
mixin LatestLoadGuard on GetxController {
  final Map<String, int> _loadSeqs = {};
  final Map<String, CancelToken> _loadTokens = {};

  LocaleRequestGuard get _localeGuard => Get.find<LocaleRequestGuard>();

  LoadSession beginLoad([String key = LoadSession.defaultKey]) {
    final seq = (_loadSeqs[key] ?? 0) + 1;
    _loadSeqs[key] = seq;
    _cancelToken(key);
    final token = _loadTokens[key] = CancelToken();
    return LoadSession(localeGeneration: _localeGuard.capture(), loadSeq: seq, key: key, cancelToken: token);
  }

  /// الجلسة الحالية بدون بدء تحميل جديد — لتحميل صفحات إضافية تُلغى إن بدأ تحميل كامل جديد.
  LoadSession currentLoad([String key = LoadSession.defaultKey]) => LoadSession(
    localeGeneration: _localeGuard.capture(),
    loadSeq: _loadSeqs[key] ?? 0,
    key: key,
    cancelToken: _loadTokens[key],
  );

  void _cancelToken(String key) {
    final previous = _loadTokens.remove(key);
    if (previous != null && !previous.isCancelled) previous.cancel('superseded');
  }

  @override
  void onClose() {
    for (final key in _loadTokens.keys.toList()) {
      _cancelToken(key);
    }
    super.onClose();
  }

  bool _isLatest(LoadSession session) => session.loadSeq == _loadSeqs[session.key];

  bool shouldApply(LoadSession session) => _localeGuard.isCurrent(session.localeGeneration) && _isLatest(session);

  void applyIfCurrent(LoadSession session, void Function() apply) {
    if (shouldApply(session)) apply();
  }

  /// يُنهي حالة التحميل فقط إذا كانت هذه أحدث جلسة (حتى بعد إلغاء الطلب).
  void finishLoad(LoadSession session, void Function() resetLoading) {
    if (_isLatest(session)) resetLoading();
  }
}

/// الهيكل (Skeleton) يُعرض في أول تحميل فقط. التحديث بالسحب أو تحميل الخلفية لاحقاً
/// يُبقي الواجهة الحالية (قائمة أو حالة فارغة) كما هي بدل استبدالها بهياكل ثم إرجاعها.
mixin InitialLoadState on GetxController {
  bool _loadedOnce = false;

  /// قيمة تُسند إلى `isLoading` عند بدء التحميل: true فقط قبل نجاح أول تحميل.
  bool get isInitialLoad => !_loadedOnce;

  void markLoaded() => _loadedOnce = true;

  /// عند تغيّر الفلتر أو تسجيل الخروج: البيانات الحالية لم تعد صالحة فنعرض الهيكل من جديد.
  void resetInitialLoad() => _loadedOnce = false;
}
