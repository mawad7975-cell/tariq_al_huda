# قبل النشر

## مفتاح التوقيع (مرة واحدة)
    keytool -genkeypair -v -keystore release.jks -alias tariq -keyalg RSA -keysize 2048 -validity 10000

احتفظ بالملف وكلمة السر في مكان آمن، ولا ترفعه على GitHub. استخدم نفس كلمة السر للمخزن والمفتاح.

في PowerShell:

    [Convert]::ToBase64String([IO.File]::ReadAllBytes("release.jks")) | Set-Clipboard

في GitHub: Settings ثم Secrets and variables ثم Actions، وأضف:
- KEYSTORE_BASE64
- KEYSTORE_PASSWORD
- KEY_ALIAS  (القيمة: tariq)

بعدها يخرج من الـ Actions ملف APK موقّع وملف AAB لجوجل بلاي.

## صوت التذكير
لتغيير النغمة بصوتك: ضع sounds/salawat.mp3 و/أو sounds/azkar.mp3 (ملف قصير).
Android يثبّت صوت القناة عند أول تثبيت، فغيّر الصوت قبل توزيع التطبيق.
