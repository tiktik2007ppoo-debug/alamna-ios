# عالمنا بلص (Flutter) — دليل تصدير نسخة الآيفون (iOS)

هذا المشروع هو نسخة Flutter كاملة ومستقلة عن مشروع الأندرويد الأصلي، متوافقة مع **iOS و Android** بنفس الهوية البصرية والخط والأيقونات ونفس بروتوكولات التشفير والمزودات.

## كل ما تم نقله إلى Dart
1. **البنية الأساسية والتشفير:**
   - `AppVault` (`lib/core/app_vault.dart`): نفس مفاتيح وروابط التطبيق الأصلي.
   - `CryptoUtils` (`lib/core/crypto_utils.dart`): `AES-128/256-CBC` و`XOR` و`Base64` الآمن بلغة Dart الخالصة (تعمل بدون JNI أو C++).
   - `CloudflareClient`: جلب ملفات Cloudflare مع فك تشفير `AES-256-GCM` وتخزين مؤقت (`ETag` + Offline cache).
2. **جميع الباقات المدمجة (1..5):**
   - **باقة 1 (`DramaService`):** DramaLive AES-128-CBC + التحويل واختيار المصادر الاحتياطية.
   - **باقة 2 (`AymanService` + `YacineCrypto`):** Ayman TV مع fallback تلقائي إلى Elahmad.
   - **باقة 3 (`OstoraService`):** Ostora API v6.2 AES-256-CBC + استخراج الروابط والمجلدات.
   - **باقة 4 (`GnTvService`):** General TV v2.19 (Firestore -> Blogspot -> Fallback، HMAC-SHA256 `x-v3-token`، CGNAT IP matching، `.m3u`، والمجلدات الفرعية).
   - **باقة 5 (`ElahmadService`):** Elahmad TV v3.2 مع تشفير `lxd0` و`legacy`.
3. **الأفلام والمسلسلات (VOD):**
   - `ShoffreeService` للباقات المدفوعة (1 و 3).
   - `WecimaService` للباقة 4.
   - `XtreamService` و`StalkerService` و`Direct JSON` للقوائم الخارجية واليدوية.
4. **الخدمات السحابية:**
   - `AppStatusService` (`maintenance.json` و`app_status.json`).
   - `DnsService` (`dns.json` واكتشاف السيرفر الأسرع والتبديل التلقائي).
   - `ActivationService` (`codes.json`).
   - `TelegramPopupService` (`telegram.json`).
   - `WeatherService` (الطقس عبر HTTPS متوافق مع Apple ATS).
5. **تهيئة iOS كاملة:**
   - `Info.plist`: الاسم العربي، دعم روابط `http://` (`ATS`)، تشغيل الصوت بالخلفية، ودعم الطولي والعرضي.
   - **أيقونات الآيفون (`AppIcon.appiconset`):** توليد جميع المقاسات المطلوبة (من `20x20` حتى `1024x1024`) بخلفية `#050A18`.
   - ملفات البناء السحابي: `.github/workflows/build_ios.yml` و`codemagic.yaml`.

## كيف تصدّر ملف `.ipa` للآيفون من ويندوز (بدون جهاز Mac)؟

### الطريقة 1: GitHub Actions (مجانية)
1. ارفع مجلد `Alammna_Flutter` إلى مستودع خاص على GitHub.
2. افتح تبويب **Actions** ثم شغّل **Build iOS IPA**.
3. حمّل الملف `AlammnaPlus-unsigned.ipa` من **Artifacts**.
4. ثبّته على الآيفون عبر **Sideloadly** أو **AltStore** أو **SideStore**.

### الطريقة 2: Codemagic
1. اربط المستودع بموقع [Codemagic](https://codemagic.io).
2. سيتعرّف تلقائياً على ملف `codemagic.yaml`.
3. شغّل البناء لتحصل على `AlammnaPlus-unsigned.ipa`.

### الطريقة 3: جهاز Mac + Xcode (TestFlight / App Store)
```bash
flutter pub get
cd ios && pod install && cd ..
open ios/Runner.xcworkspace
```

## ملاحظة تقنية مهمة على iOS
- مشغل الفيديو يعتمد على **AVPlayer** الأصلي للآيفون (`video_player`)، وهو ممتاز لبث **HLS (`.m3u8`)** و**MP4**.
- بعض البثوث النادرة المحمية بـ **ClearKey DASH (`.mpd`)** أو تغليف `PNG-1280` الخاص بـ ExoPlayer على أندرويد قد تحتاج لاحقاً إضافة مشغل مبني على **VLC (`flutter_vlc_player`)** أو بروكسي محلي داخل التطبيق إذا لم يدعمها `AVPlayer`.
- خدمات **Firebase iOS** و**AdMob iOS** تحتاج ملفاتك الخاصة (`GoogleService-Info.plist` وApp ID جديد لـ iOS من لوحة AdMob).
