# بناء الـAPK على جهاز صغير

> **قاعدة من صاحب المشروع (٢١ ديسمبر ٢٠٢٦):** ممنوع بناء APK أو رفع release من غير موافقة صريحة منه.
> بعد أي تعديل: كود + اختبارات + سكرين شوت، وبس. البناء لما يقول «ابني».

البناء محتاج **JDK 17** (مش 11) و**Ninja**، وذاكرة معقولة. التلاتة دول كانوا سبب فشل البناء على جهاز ٢ جيجا رام.

## الخطوات اللي بتشتغل

```bash
# 1) JDK 17 (لو الجهاز فيه 11 بس)
mkdir -p /tmp/jdk17
curl -sL -o /tmp/jdk17.tar.gz \
  "https://api.adoptium.net/v3/binary/latest/17/ga/linux/x64/jdk/hotspot/normal/eclipse"
tar xzf /tmp/jdk17.tar.gz -C /tmp/jdk17 --strip-components=1
export JAVA_HOME=/tmp/jdk17
export PATH=$JAVA_HOME/bin:$PATH
flutter config --jdk-dir=/tmp/jdk17

# 2) Ninja (بيطلبها موديول jni جوه Gradle)
pip install ninja
export PATH=$HOME/.local/bin:$PATH

# 3) البناء
flutter build apk --release --target-platform android-arm64
```

## ليه `android/gradle.properties` بيتظبط

القالب بيحط `-Xmx8G`، وده أكبر من ذاكرة أجهزة كتير فالـGradle daemon بيتقتل من غير رسالة واضحة
(`Gradle build daemon disappeared unexpectedly`). القيمة اللي في الريبو دلوقتي ٩٠٠ ميجا،
وبتشتغل للنسختين debug وrelease. لو على جهاز أكبر وعايز بناء أسرع، ارفعها.

## ملاحظة عن الوقت

بناء الـrelease على معالج واحد بياخد أكتر من دقيقتين. لو الأداة اللي بتشغل الأوامر بتقطع
الأمر بعد دقيقتين، ابنِ لمعمارية واحدة (`--target-platform android-arm64`) عشان يخلص في الوقت.
