# تحديث ومراجعة تطبيق طريق الهدى (`tariq_al_huda`)

## 1. ملخص التغييرات

### الملفات المعدّلة
- `pubspec.yaml`: تسجيل مجلدات أصول الوضوء والصلاة (`assets/worship/wudu/` و`assets/worship/prayer/`).
- `lib/core/theme/app_theme.dart`: توحيد الهوية البصرية (الزمردي `#0F4C3A`، الذهبي الهادئ `#B08D3E` / `#D4B26A`، والورق الدافئ في النهاري `#F6EEDB` / `#FCF7EA` مع الداكن الهادئ `#0E1B17` / `#162822`).
- `lib/features/home/home_menu_screen.dart`: إضافة بطاقة الوصول السريع لمكتبة الوضوء والصلاة وتوحيد أيقونات الشبكة الرئيسية.
- `lib/features/library/library_screen.dart`: إضافة مدخل «الوضوء والصلاة» وتوحيد بطاقات المكتبة.
- `lib/features/quran/quran_audio_player_bar.dart`: إصلاح ملاحظة التحليل `prefer_const_constructors`.
- `lib/features/quran/quran_screen.dart`: إزالة زر «تحميل المصحف كاملاً» الموضوع بالخطأ داخل نافذة تأكيد حذف السورة.
- `lib/features/quran/quran_reader_screen.dart`: تحويل عرض الآيات من `SingleChildScrollView + Column` إلى `ListView.builder` لتسريع فتح وتمرير السور الكبيرة (مثل البقرة).
- `lib/features/azkar/azkar_data.dart`: تصنيف الأذكار والأدعية إلى 6 مجموعات موضوعية واضحة دون تعديل أي نص، وإضافة دوال التحميل والحفظ المحلي للصوتيات المسجلة.
- `lib/features/azkar/azkar_categories_screen.dart`: عرض المجموعات مع أزرار «استماع للمجموعة» و«تحميل المجموعة» ومؤشر التوفر دون إنترنت، وإضافة عداد تسبيح تفاعلي بالضغط مع اهتزاز خفيف، وقراءة متواصلة.
- `lib/features/library/books_screen.dart`: فهرسة الكتب الكبيرة والأحاديث محلياً لتسريع الفتح، عرض أسماء الكتب العربية لصحيحي البخاري ومسلم، عرض أسماء السور العربية في التفسير الميسر مع مؤشر تقدم التحميل، إضافة التشغيل المتتابع وتكبير/تصغير الخط وحفظ موضع القراءة في `ReadScreen`، وإظهار شارات التوفر دون إنترنت.
- `lib/features/library/stories_screen.dart`: إصلاح تحذير `unawaited_return_in_try_block`، وحفظ قائمة القصص محلياً لتعمل دون إنترنت، وإضافة شارة «متاح دون إنترنت» وزر الحذف من الجهاز.
- `lib/features/library/learn_screen.dart`: حفظ مقاطع التلاوة محلياً عند التشغيل وإضافة زر لتحميل السورة كاملة للحفظ دون إنترنت.
- `lib/features/settings/settings_screen.dart`: تحسين شاشة الحقوق ببطاقة بديلة واضحة عند عدم دمج `assets/rights/rights.png` محلياً.
- `test/widget_test.dart`: إضافة اختبارات لتجميع الأذكار، وأسماء كتب البخاري ومسلم، والتحقق من ملفات مكتبة الوضوء والصلاة.

### الملفات الجديدة
- `lib/features/library/hadith_book_names.dart`: خريطة أسماء الكتب العربية لصحيح البخاري وصحيح مسلم.
- `lib/features/worship/worship_data.dart`: نماذج ومحملات بيانات الوضوء والصلاة مع دالة التحقق من سلامة الأصول (`verifyWorshipAssets`).
- `lib/features/worship/worship_library_screen.dart`: شاشة مستقلة لتعليم الوضوء والصلاة خطوة بخطوة بالصور التوضيحية والشرح الصوتي المتتابع، مع جدول الركعات وأركان الصلاة.
- `assets/worship/README.md`: توثيق هيكل أصول الوضوء والصلاة وفصل الرسوم المؤقتة للمعاينة.
- `assets/worship/wudu/steps.json` و`assets/worship/wudu/step_01.png` .. `step_08.png`: بيانات ورسوم توضيحية مؤقتة لخطوات الوضوء ودعاء ما بعده.
- `assets/worship/prayer/steps.json` و`assets/worship/prayer/step_01.png` .. `step_09.png`: بيانات ورسوم توضيحية مؤقتة لصفة الصلاة والركعات والأركان.
- `README_UPDATE.md`: هذا الملف التوضيحي.

### ملفات يُنصح بمراجعتها أو حذفها
- لا توجد ملفات محذوفة إجبارياً؛ يُنصح عند التجهيز للنشر النهائي بمراجعة واستبدال الرسوم المؤقتة داخل `assets/worship/wudu/*.png` و`assets/worship/prayer/*.png` برسوم معتمدة، والتأكد من نسخ `assets/rights/rights.png` أثناء البناء.
- الحفاظ على `android/app/build.gradle.kts` (`com.eldoksh.tariqalhuda` وإعدادات التوقيع) كما هو دون تغيير.

## 2. نتائج الفحص والاختبارات (`flutter analyze` و`flutter test`)
- `flutter analyze`: **No issues found!** (0 أخطاء، 0 تحذيرات).
- `flutter test`: **All 6 tests passed!** (نجاح جميع الاختبارات الستة).
