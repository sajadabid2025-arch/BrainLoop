# BrainLoop work checkpoint

Updated: 2026-09-29 (Asia/Kabul)

## Source of truth

The user-provided `BrainLoop-Flutter-Source.zip` was materialized and compared byte-for-byte with the current local archive (matching SHA-256 `8de7cb40da03e80e2602402cc9b6e2a06934fe67c0df6a850405a8b00d7950bb`). Work continues in the existing `brainloop/` tree. No parallel replacement project was created.

## Files inspected

The complete recursive inventory was captured with `rg --files -uu`: `pubspec.yaml`, `analysis_options.yaml`, `README.md`, `docs/ARCHITECTURE.md`, all files under `lib/` (app, core, data, localization, design, features, shared), three existing tests, Android Gradle/manifest/Kotlin/resources, and bootstrap scripts. The archive contains 36 files and no generated Drift code or full platform runners.

## Existing systems

Flutter/Riverpod/GoRouter; Drift SQLite guest profile and install ID; atomic coins/diamonds wallet ledger; XP, level, 24 game definitions/challenge factory, mission/achievement/streak/daily systems; inventory, shop, vector characters, themes/effects; local event queue; responsive five-destination shell; 21 locale choices with RTL basics; future PHP service contracts; tests.

## Problems discovered at takeover

- `flutter` and `dart` executables are absent. Drift generated code is absent. Flutter build/analyze/test have never been verified in this environment.
- Only Android has partial platform files. iOS, Windows and macOS runners need generation; Android release currently uses debug signing.
- One broad `AppSnapshot` queries up to 1,000 sessions and refreshes almost every screen after each mutation. Statistics are calculated from capped rows, so lifetime figures can become inaccurate.
- Schema version 1 has only `onCreate`; future upgrades would not migrate. Session and event queries need a migration plan and bounded loading.
- Game modes are partly metadata; endless is fixed at 10 rounds, zen retains lives. Some games share shallow mechanics or have short/ambiguous content pools. The current test only checks challenge generation, not round completion.
- Most user-visible text is hard-coded English; only initial navigation/onboarding keys are translated. Word games have only an English pack.
- Ads and Google sign-in are no-op contracts. They need platform IDs/configuration and real integration; PHP cloud verification does not exist.
- Theme differentiation, avatar art, effects, sound, accessibility, responsive QA and release assets need further work. No device profiling has occurred.

## Work completed in this continuation

- Confirmed archive identity and inspected the recursive project structure and main systems.
- Confirmed Flutter/Dart are unavailable locally; official package and migration documentation reviewed.

## Remaining work / gates

Preserve and improve the existing tree. Attempt SDK acquisition, generation, `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `flutter analyze`, `flutter test`, and platform builds. Refactor state and statistics, add migrations and tests, harden game modes/content, improve localization/UX and document configuration-dependent ad/sign-in work. Do not claim runtime/build/performance gates passed without executing them.

## ادامهٔ ۲۰۲۶-۰۹-۲۹ — وضعیت جدیدتر و معتبرتر

### انجام شد

- پشتیبان قابل‌بازیابی `BrainLoop-Continuation-Checkpoint.zip` از همین سورس فعلی، با runnerهای Android/iOS/macOS/Windows، ساخته و ذخیره شد. فایل‌های تولیدی ناخواستهٔ Flutter مانند تست counter و MainActivity تکراری حذف شدند؛ شناسهٔ Android اصلی `com.brainloop.app` حفظ شد.
- schema v2: مهاجرت افزایشی v1، `normalized_score`، metadata تلاش/تأیید صف رویداد، و index روز/بازی. داده‌های قبلی حذف نمی‌شوند.
- `AppSnapshot` اکنون فقط ۲۰ session اخیر را نگه می‌دارد. `statistics()` از `COUNT/SUM/AVG/MAX/GROUP BY` استفاده می‌کند؛ `sessionsPage` تاریخچه را صفحه‌بندی می‌کند. `refreshDomains` فقط بخش‌های تغییرکرده را از SQLite می‌خواند؛ providerهای جداگانهٔ profile/wallet/settings/streak/missions/achievements/inventory/records/daily اضافه شدند. خرید cosmetic دیگر sessionهای تاریخی را برای achievementهای نامربوط نمی‌خواند.
- حالت‌های Endless/Zen/Hardcore و زمان پیش‌نمایش بر اساس difficulty اصلاح شدند؛ Word Builder با حروف تکراری، Word Rush، Memory Cards، مکث بازی و جایزهٔ Daily بازبینی شدند. تست‌های migration، صف رویداد، خرید تکراری، ۱۰٬۰۰۰ session، mode/difficulty و Daily افزوده شد.
- ThemeMode.system به تغییر روشن/تاریک سیستم واکنش نشان می‌دهد؛ localization delegateهای خود Flutter اضافه شده‌اند.

### واقعاً آزمایش شد

- SHA-256 آرشیو رسمی Flutter 3.47.5 تأیید شد. نسخهٔ Dart 3.13.4 اجرا شد؛ نسخهٔ Flutter از snapshot اصلی چاپ شد.
- بررسی مستقیم SQL با Python sqlite3: مسیر نصب تازه و مهاجرت v1→v2 اجرا شدند؛ session قبلی با `normalized_score=800` و event قبلی حفظ شدند. در دادهٔ آزمایشی ۱۰٬۰۰۰ session، `recent20` حدود ۰٫۴ ms، aggregate اصلی حدود ۰٫۳ ms، و `GROUP BY game_id` حدود ۲٫۱ ms در همین محیط بود. این اعداد فقط زمان پرس‌وجوی SQLite هستند، نه زمان UI/دستگاه واقعی.
- `dart format` پیش از تازه‌ترین ویرایش‌ها اجرا شد؛ اجرای دوباره لازم است.

### مسدود / باقی‌مانده

- محیط پس از وقفه SDK/cache را از `/tmp` پاک کرد. SDK دوباره دریافت شد، اما wrapper آن هنگام راه‌اندازی snapshot بازسازی‌شده با `Bus error (7)` متوقف می‌شود؛ snapshot رسمی به‌طور مستقیم اجرا می‌شود. `flutter doctor -v` از snapshot اصلی در حال بررسی است.
- `pub.dev` از shell با timeout مواجه است؛ cache بسته‌های پروژه در این محیط موجود نیست. `flutter pub get`، Drift generation، `flutter analyze/test` و build هنوز PASS نشده‌اند. پس از دسترسی بسته‌ها باید فوراً اجرا شوند.
- audit عمیق هر ۲۴ بازی، UI/RTL/دسترس‌پذیری، AdMob/Google Sign-In واقعی، صدا، localization کامل، profiling دستگاه و release signing هنوز تکمیل نشده‌اند. از موفقیت این موارد ادعا نشود.

### پیشرفت بعدی

- `refreshDomains` برای actionهای profile/wallet/settings/streak/missions/achievements/inventory/records/daily وصل شد؛ `statisticsProvider` فقط هنگام نمایش آمار خوانده می‌شود. صفحهٔ Achievement با `ListView.builder` بازسازی شد و Shop فهرست مالکیت را یک بار index می‌کند.
- بازی‌ها: مسیر `Path Memory` اکنون از خانه‌های واقعاً مجاور ساخته می‌شود؛ `Word Search` مسیر افقی/عمودی معتبر دارد؛ `Color Recall` نمونه و انتخاب رنگی با نشانهٔ غیررنگی دارد؛ `Connect Paths` خط مسیر انتخابی را رسم می‌کند؛ `Code Breaker` در سطوح بالا چهار رقمی می‌شود؛ لغات سخت طولانی‌تر می‌شوند. وضعیت pause پاسخ در حال حل هم اصلاح شد.
- ۱۰۰ achievement اکنون نام، توضیح، icon و جایزهٔ متفاوت دارند. IDهای قبلی حفظ شدند؛ targetهای ناممکن Exploration/Collection اصلاح شدند.
- اجرای واقعی منطق `ChallengeFactory` در Dart مستقل از وابستگی‌های Flutter: ۳۰٬۰۰۰ دور برای ۲۴ بازی × ۵ درجه × ۲۵۰ seed بدون نقض invariantهای جواب/گزینه/مسیر/کد گذشت. این جایگزین تست widget یا QA دستگاه نیست.
- `flutter pub get` آنلاین پس از timeout ۲۰ ثانیه پایان نیافت؛ `dart pub get --offline` نبود `drift_dev` در cache را گزارش کرد. `flutter doctor -v` از snapshot اصلی بیش از یک دقیقه بی‌خروجی ماند و متوقف شد. SDK wrapper بازسازی snapshot خراب می‌کند، ولی snapshot اصلی مستقیم نسخه را گزارش می‌دهد. بنابراین analyze/test/build هنوز تأیید نشده‌اند.
- Android release دیگر کلید debug را به release وصل نمی‌کند. iOS/macOS شناسهٔ `com.brainloop.app` و نام BrainLoop، Windows عنوان BrainLoop دارند. فایل `pubspec.lock` تولیدی نامعتبر (JSON نامربوط به پروژه) حذف شد؛ قفل معتبر باید پس از `pub get` ساخته شود.

### ادامهٔ همین نوبت — پس از Milestone 2

- پیام‌ها و گزارش‌های مستقیم به کاربر از این مرحله به فارسی/دری هستند. آرشیوهای قابل‌بازیابی `BrainLoop-Continuation-Checkpoint.zip` و `BrainLoop-Continuation-Milestone-2.zip` پیش از تغییرات جدید ذخیره شده‌اند.
- ثبت نتیجه اصلاح شد: `GameResult.victory` وضعیت واقعی تمام‌شدن دور، پایان زمان و تمام‌شدن جان را مشخص می‌کند؛ نتیجهٔ نیمه‌تمام به‌اشتباه برد نمی‌شود. schema v3 ستون `sessions.won` دارد و migrationهای v1→v3 و v2→v3 بدون حذف داده افزوده شدند. بازگردانی رکورد پیشین از `bestScores` تمام تاریخچه انجام می‌شود، بنابراین نتیجهٔ جدید به‌اشتباه «New personal best» نمی‌شود.
- صفحه‌های Home، Games، Rewards، Profile، Settings و Shop اکنون domainهای لازم را با Riverpod `select` یا providerهای متمرکز دنبال می‌کنند. تعویض theme یا کیف پول sessionهای تاریخی را بارگیری نمی‌کند. در عرض کم، انتخاب حالت روشن/تاریک با Wrap به جای کنترل سه‌قسمتی ثابت نمایش داده می‌شود. برای ۲۴ theme، canvas و surface مستقل و خوانا افزوده شد.
- تست نتیجهٔ ناقص/باخت، schema تازهٔ v3، v1→v3 و v2→v3 افزوده شد. آزمایش مستقیم SQLite برای نصب تازه و v1→v3 گذشت؛ با ۱۰٬۰۰۱ session زمان recent20 حدود ۰٫۱۸ ms، overview حدود ۰٫۵۸ ms، grouped statistics حدود ۱٫۰۱ ms در این محیط بود. این profiling دستگاه یا Flutter نیست.
- `dart format lib test` اجرا و فایل‌ها قالب‌بندی شدند؛ نبود `flutter_lints` در cache هشدار resolution می‌دهد. `flutter pub get` پس از ۴۵ ثانیه با `Failed to update packages` پایان یافت. `flutter analyze/test/build` و Drift generation هنوز قابل اجرای معتبر نیستند. ادعای PASS نشود.
- هنوز AdMob و Google Sign-In واقعی، localization کامل، QA روی دستگاه و release assets تکمیل نشده‌اند. `README.md` و `docs/ARCHITECTURE.md` باید با schema v3 و runnerهای فعلی هماهنگ شوند.

### ادامهٔ تازه پس از بازگشت پوشهٔ موقت — ۲۰۲۶-۰۹-۲۹

**بازیابی:** پوشهٔ موقت پس از وقفه به schema v2 و checkpoint قدیمی‌تر برگشته بود. آرشیو معتبر `BrainLoop-Continuation-Milestone-3.zip` از ادامهٔ همین پروژه بازیابی و روی همان درخت منبع اعمال شد؛ نسخهٔ قدیمیِ موجود پیش از بازیابی جداگانه نگه داشته شد. فایل `pubspec.lock` موجود JSON نامعتبر و متعلق به حل وابستگی‌های این پروژه نبود، بنابراین حذف شد. از سورس بازیابی‌شده بلافاصله `BrainLoop-Continuation-Milestone-4.zip` به‌عنوان پشتیبان مستقل ذخیره شد. تغییرات پس از Milestone 3 که پیش از وقفه آرشیو نشده بودند (از جمله AdMob/Google Sign-In و polish بیشتر بازی‌ها) در پوشهٔ فعلی حاضر نیستند و نباید به‌اشتباه انجام‌شده شمرده شوند.

**انجام شد:** سیستم اعلان داخل برنامه روی همان سورس افزوده شد: schema v4 با دو جدول `announcements` و `announcement_receipts`، مهاجرت افزایشی v1/v2/v3→v4، محتوای واقعیِ آفلاین با پنج ترجمه و English fallback، لیست اعلان‌ها روی Home، اعلان آغازین پس از اولین فریم، گزینه‌های «بعداً/خواندن/دیگر نشان نده»، ذخیرهٔ وضعیت و guard مسیرهای داخلی. «بعداً» فقط در همان اجرای برنامه تعویق دارد. `AnnouncementService` و مسیر آیندهٔ `/api/announcements` برای PHP آماده‌اند؛ هیچ درخواست شبکه‌ای در startup افزوده نشده است. هدر Home در عرض کم برای زنگ اعلان و کیف پول دو ردیف می‌شود. README و مستند معماری با وضعیت فعلی اصلاح شدند.

**واقعاً آزمایش شد:** SQL جدول‌های اعلان برای نصب تازه و ارتقا از schema v3، با حفظ مقدار کیف پول و receipt پس از تغییر محتوای اعلان، در Python sqlite3 اجرا شد. تست‌های Flutter برای دریافت/خواندن/عدم نمایش مجدد/مسیر نامعتبر و مهاجرت v3 اضافه شده‌اند ولی به‌علت نبود SDK اجرا نشده‌اند. `flutter pub get` در ادامهٔ قبلی چند بار timeout شد و آخرین تلاش با exit 124 و `Failed to update packages` پایان یافت. `dart format --set-exit-if-changed .` در محیط قبلی پیش از بازگشت پوشه اجرا و برای آن نسخه exit 0 داشت، اما روی ویرایش‌های تازه اجرا نشده است. SDK و snapshot موقتی پس از بازگشت پوشه وجود ندارند؛ `dart`/`flutter` در PATH هم نیستند. پس `build_runner`، `flutter analyze`, `flutter test`, Android/Windows build و QA دستگاه برای این سورس PASS نیستند.

**باقی‌مانده:** بازسازی/تأیید AdMob و optional Google Sign-In پس از دسترسی پایدار به بسته‌ها؛ اجرای کامل test/analyze/build و رفع خطاهای احتمالی؛ ترجمهٔ تمام UI و ARB، آزمایش واقعی RTL/عرض‌ها/دسترس‌پذیری، art/audio/effect، profiling و انتشار. آرشیو نهایی باید حاوی همین تغییرات تازه باشد، بدون کلید و cache.

**دروازه‌های اجراشده در همین محیط:** `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug` هرکدام exit 127: `flutter: command not found`. `dart run build_runner build --delete-conflicting-outputs` exit 127: `dart: command not found`. بنابراین تولید Drift، تحلیل، تست Flutter و APK انجام نشده‌اند. Windows build به ابزار Windows نیاز دارد و این محیط Linux است. هیچ‌یک از این دروازه‌ها تأیید نشده‌اند.

## ادامهٔ ۲۰۲۶-۰۹-۳۰ — سیستم In-App Announcement

**انجام شد:** سورس فعلی و checkpoint قبلی بررسی شد؛ تغییرات پیشین حفظ شدند. مدل اعلان با `id/title/message/imageUrl/icon/primaryButtonText/primaryButtonAction/secondaryButtonText/priority/startAt/endAt/showOnce/showOnEveryLaunch/maxShows/allowDontShowAgain/dismissible/targetLanguage/targetPlatform/minAppVersion/maxAppVersion/createdAt` و نوع/مخاطب/segment کامل شد. وضعیت محلی `unseen/seen/read/dismissed/dontShowAgain` همراه `showCount/firstSeenAt/lastSeenAt/lastShownLaunchId` در schema v5 ذخیره می‌شود. مهاجرت افزایشی v4→v5 داده و receipt قبلی را حفظ می‌کند و نمونهٔ قدیمیِ نمایان برای همه را غیرفعال می‌سازد.

**انجام شد:** `AnnouncementService` و `CachedAnnouncementService`، کش معتبر SQLite، parsing مقاوم در برابر رکورد خراب، انتخاب اعلان با اولویت و هدف‌گیری محلی (guest/signed-in، Free/Premium، platform، language، version و segment) افزوده شدند. Home پس از اولین frame بررسی می‌کند؛ refresh احتمالی آیندهٔ PHP در پس‌زمینه است و نمایش Home منتظر آن نمی‌ماند. فقط یک modal باز می‌شود. تصویر HTTPS اختیاری، icon محدود، دکمه‌ها، RTL، عرض محدود desktop و Reduce Motion پشتیبانی شدند. action فقط routeهای داخلی مجاز یا `reward:claim` است؛ claim جایزه فعلاً false برمی‌گرداند و کیف پول را تغییر نمی‌دهد. رویدادهای `announcement_seen/read/dismissed/dont_show_again/action_clicked` در صف محلی ثبت می‌شوند. نمونهٔ توسعه فقط با `--dart-define=BRAINLOOP_DEMO_ANNOUNCEMENT=true` در debug فعال است؛ release آن را غیرفعال می‌کند. endpoint آینده `GET /api/announcements/active` و جدول‌های پیشنهادی PHP در مستندات ثبت شدند؛ PHP ساخته نشد.

**تست افزوده شد، ولی هنوز اجرا نشده:** show-once، every-launch/maxShows، suppression، dismiss، تاریخ و اولویت، platform/language/version/audience/segment، پایداری پس از restart، event queue، مهاجرت v4→v5، دادهٔ خراب، عدم اعطای ارز از reward، RTL در عرض ۳۲۰ و smoke اجرای Home بدون سرور.

**واقعاً آزمایش شد:** Python sqlite3، SQL نصب تازهٔ v5 و مهاجرت v4→v5 با حفظ receipt را اجرا کرد. SQL insert/upsert و بقای receipt گذشت؛ `EXPLAIN QUERY PLAN` استفاده از `idx_announcements_active_priority` را نشان داد. این آزمایش جایگزین Flutter test نیست.

**مسدود:** `dart format ...` exit 127 (`dart: command not found`)، `flutter analyze` و `flutter test test/announcement_test.dart test/repository_test.dart` exit 127 (`flutter: command not found`). SDK موقتیِ نوبت قبلی در محیط فعلی وجود ندارد؛ pub.dev نیز پیش‌تر timeout می‌شد. بنابراین formatter/analyzer/widget/database tests، اجرای برنامه و ساخت platform هنوز PASS نیستند. پس از دسترسی به SDK و dependencies، اول `flutter pub get` و `dart run build_runner build --delete-conflicting-outputs`، سپس formatter/analyzer/test/build اجرا و خطاهای احتمالی اصلاح شوند.

**ادامهٔ بازبینی همین نوبت:** guard سراسری Riverpod افزوده شد تا بازگشت به Home یا پایان دیرهنگام refresh، اعلان خودکار دوم را در همان اجرای برنامه باز نکند. refresh اختیاری خطاهای هم‌زمان و ناهم‌زمان را بدون اثر روی Home می‌گیرد. تصویر اعلان هنگام بارگذاری یا قطع اینترنت به icon سبک برمی‌گردد و اندازهٔ decode محدود شده است؛ عنوان Semantics و Reduce Motion در مرکز اعلان هم اعمال می‌شود. تست widget برای refresh دیرهنگام/یک modal و تست مهاجرت receipt قدیمیِ suppressed افزوده شد. این تست‌ها هنوز به‌علت نبود Flutter/Dart اجرا نشده‌اند.

**تأیید همین ویرایش:** آزمایش مستقل Python sqlite3 برای انتقال `suppressed_at` و `read_at` نسخهٔ v4 به ستون‌های v5 گذشت. تلاش دوبارهٔ `dart format`، `flutter analyze` و `flutter test test/announcement_test.dart test/repository_test.dart` هر سه با exit 127 و `command not found` متوقف شدند. اجرای واقعی Flutter همچنان باز است؛ ZIP سورس تازه پس از این checkpoint ساخته می‌شود.

## ادامهٔ ۲۰۲۶-۱۰-۳۰ — JSON localization foundation

**انجام‌شده:** سورس ZIP موجود بدون بازسازی پروژه استخراج شد؛ schema v5 و اعلان‌ها دست‌نخورده ماندند. ۲۱ فایل `assets/lang/*.json` ساخته شد: English شامل واژگان موجود و ۲۰ زبان دیگر شامل ترجمه‌های ناوبری/شروعِ موجود در سورس. `tr(language,key)` اکنون می‌تواند از cache حافظهٔ JSON استفاده کند و برای کلیدهای فاقد ترجمه به English و سپس واژگان قدیمی برگردد. فایل انگلیسی و زبان انتخاب‌شده هنگام آغاز برنامه بارگذاری می‌شوند؛ assets در pubspec ثبت شدند.

**محدودیت:** این فقط زیربنای مهاجرت است، نه ترجمهٔ کامل UI. تعویض زبان در زمان اجرا هنوز به اتصال async loader به کنترل انتخاب زبان نیاز دارد؛ سایر رشته‌های hard-coded هنوز باقی‌اند. طراحی سه صفحه، AdMob، Google Sign-In، art/audio و QA هنوز کامل نشده‌اند. تغییرات این نوبت با Flutter کامپایل نشده‌اند.

**دروازه‌ها:** اجرای `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `dart format .`, `flutter analyze`, `flutter test`, `flutter build apk --debug`, `flutter build windows` همگی به علت نبود executableهای Flutter/Dart در محیط با command not found متوقف شدند. هیچ PASS ادعا نمی‌شود.

## ادامهٔ ۲۰۲۶-۱۰-۳۰ — Reference UI / client integrations (this ZIP)

### منبع و حفظ داده
- **مبنای ادامه:** `BrainLoop-Flutter-Source-Final.zip` تحویل قبلی، نه ZIP قدیمی اعلان. سورس اصلی پروژه در همان مسیر ادامه داده شد؛ پروژهٔ Flutter جدید ساخته نشد.
- `lib/core/data/database.dart` و schema v5 و همهٔ migrationها، `announcements.dart`، کد ۲۴ بازی، فهرست آیتم‌ها، شناسه‌های ownership و رویدادها تغییر داده نشده‌اند.

### انجام شد — در کد (هنوز نیازمند اجرای Flutter)
- `lib/core/design/brain_style.dart`: توکن‌های رنگی، گرادیان‌های سبک، سطوح سازگار با حالت تاریک، رنگ دستهٔ بازی، سایه، آیکون/تصویرسازی برداری با ویجت واقعی.
- طراحی‌های Home/Games/Shop به تصاویر مرجع نزدیک‌تر شدند: کارت چالش با متن و دکمهٔ واقعی، Quick Play، Grid دو ستونهٔ بازی‌ها، فیلتر جستجو و قلب، کارت‌های پاستلی با رکورد، پیش‌نمایش آیتم در فروشگاه و BottomSheet جزئیات. مسیرهای موجود، دادهٔ واقعی و منطق خرید/تجهیز حفظ شدند.
- منوی پایینی پنج‌مقصدی سفارشی شد و NavigationRail دسکتاپ حفظ شد. صفحهٔ Result رنگ‌بندی جدید گرفت. شخصیت‌های برداری، جزییات لباس/لوازم بیشتر براساس index موجود گرفتند؛ **۲۰ شخصیت هنوز کیفیت تصویر مرجع را به‌طور کامل ندارند**.
- localization: تغییر زبان ابتدا JSON را یک بار بارگذاری و سپس در حافظه ذخیره می‌کند؛ `tr(language,key,{...})` جایگزینی placeholder دارد؛ نگاشت‌های JSON تو در تو نیز flatten می‌شوند. کلیدهای Home/Games/Shop/Rewards/Profile و Result به انگلیسی، ترجمه‌های مهم دری و تعدادی پشتو افزوده شدند. ۲۱ فایل JSON معتبرند؛ **ترجمهٔ کامل همهٔ رشته‌ها/زبان‌ها هنوز انجام نشده است**.
- AdMob: `google_mobile_ads: ^7.0.0` (سازگار با حداقل Dart 3.9)، SDK adapter برای Rewarded و policy-gated Interstitial، واحدهای رسمی تست فقط در debug و جلوگیری از بارگذاری تبلیغات واقعی بدون Unit ID در release. Rewarded تنها پس از callback `onUserEarnedReward` true می‌شود؛ دکمه‌های Watch & Earn در Rewards اضافه شدند. ثبت `ad_rewards`، محدودیت روزانهٔ پنج پرداخت، ledger اتمیک و رکورد event در تراکنش واحد؛ schema تغییر نکرده است.
- Google Sign-In: adapter اختیاری `google_sign_in: ^7.2.0` با API جدید؛ دکمهٔ Account/Profile، guest data بدون تغییر، `google_subject` به عنوان لینک محلی؛ هیچ cloud backup ادعا نمی‌شود. تنظیم OAuth/SHA در کنسول گوگل همچنان لازم است.
- تست‌های جدید برای جایزهٔ تکراری/limit/ledger و JSON fallback/interpolation نوشته شده‌اند ولی اجرا نشده‌اند.

### پیکربندی Android / iOS
- `android/app/src/main/AndroidManifest.xml` شامل metadata اپ AdMob است. Android Gradle از `BRAINLOOP_ADMOB_APP_ID` برای App ID انتشار می‌خواند؛ در نبودش App ID تست گوگل قرار می‌گیرد. **پیش از انتشار باید App ID واقعی جایگزین شود.**
- `ios/Runner/Info.plist` فعلاً App ID تست گوگل دارد؛ قبل از انتشار باید مقدار واقعی و سایر تنظیمات پلتفرم تکمیل شوند.
- Unit IDهای release فقط با `--dart-define=BRAINLOOP_REWARDED_UNIT=...` و `--dart-define=BRAINLOOP_INTERSTITIAL_UNIT=...` استفاده می‌شوند؛ در debug همیشه Unit ID تست است.
- Google OAuth Android/iOS بر اساس تنظیمات رسمی و کلید امضای واقعی هر پلتفرم باید پیکربندی شود.
- Interstitial adapter پیاده‌سازی شده ولی فراخوانی automatic آن هنوز فعال نشده است؛ سیاست پیش‌فرض `interstitialEnabled=false` است. Double Reward, Hint, Extra Life, Save Streak ad flows هنوز متصل نیستند. سمت سرور برای اعتبارسنجی جوایز وجود ندارد و این implementation تنها sandbox/local است.

### تست واقعی همین محیط
- ساختار ۲۱ فایل JSON از طریق Python `json.loads` با موفقیت خوانده شد. بررسی ایستا نشان داد schema v5 همچنان در فایل اصلی است و migrationها حفظ شده‌اند.
- تلاش اجرای `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `dart format .`, `flutter analyze`, `flutter test`, `flutter build apk --debug`, `flutter build windows` همه exit 127 دادند: `flutter`/`dart` در PATH وجود ندارند. **هیچ build/analyze/test یا QA دستگاهی PASS نشده است**. بدون نصب SDK و دسترسی pub.dev امکان تضمین build نیست.

### اولویت‌های باقی‌مانده
1. Flutter SDK و وابستگی‌ها را فراهم کنید؛ `pub get`، `build_runner`، format، analyze و tests/build اجرا شوند و هر خطای کامپایل اصلاح شود. `database.g.dart` را هرگز دستی نسازید.
2. تمام صفحات و وضعیت‌های کوچک/بزرگ، RTL و dark و ۲۴ بازی به‌صورت دستی تست شوند. اعمال تنظیمات Google/AdMob و callbackهای SDK در Android/iOS آزمایش شود.
3. migration کامل متن‌های hard-coded به JSON با ترجمهٔ بررسی‌شدهٔ هر ۲۱ زبان، game dictionaries جدا، تصاویر characterهای حرفه‌ای، موسیقی/صدا/افکت، visual polish بیشتر، سیاست آگهی و ضدسوءاستفادهٔ سروری تکمیل شود.
4. اجرای release signing، review policy گوگل پلی، و تست عملکرد روی دستگاه‌های واقعی.

**این ZIP یک checkpoint قابل ادامه و دارای تغییرات واقعی است؛ نباید آن را نسخهٔ نهایی تأییدشدهٔ Google Play معرفی کرد.**
