# XS

تطبيق آيفون يوقّع ملفات IPA مباشرة على الجهاز (SwiftUI + zsign + OpenSSL)، ويُبنى بالكامل على سيرفرات GitHub Actions.

## طريقة الاستخدام
1. ارفع المشروع إلى مستودع GitHub (فرع `main`).
2. يشتغل الـ workflow تلقائياً (أو من تبويب Actions → Run workflow).
3. بعد انتهائه، نزّل `XS.ipa` من **Releases → latest**.
4. الـ IPA غير موقّع: وقّعه مرة واحدة بالطريقة اللي تستخدمها حالياً ثم ثبّته.
5. داخل التطبيق: اختر IPA + شهادة `.p12` + ملف `.mobileprovision` + كلمة السر ← **وقّع** ← شارك/احفظ النتيجة.

## البنية
- `Sources/` واجهة SwiftUI + فك ضغط الـ IPA وإعادة ضغطه (ZIPFoundation)
- `native/` جسر C++ صغير لاستدعاء zsign
- `scripts/build_native.sh` يبني OpenSSL و zsign كمكتبات ثابتة لـ iOS arm64
- `.github/workflows/build.yml` البناء والنشر

## ملاحظات
- التوقيع يحتاج شهادة وملف provisioning صالحين.
- إذا فشل البناء في خطوة zsign، أرسل لي سجل الخطأ وأعدّل السكربت.
