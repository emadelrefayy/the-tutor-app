plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.examnight.exam_night"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // لينت أندرويد في بناء الـrelease بيقع على GitHub Actions بـOutOfMemoryError
    // جوه مكتبة shared_preferences (باج في lint نفسه، مش في كودنا). الـanalyze
    // والاختبارات بتشتغل في الـworkflow، فاللينت مش محتاجينه في البناء.
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.examnight.exam_night"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // مفتاح التوقيع الثابت للريليز.
    //
    // قبل كده كنا بنوقّع بمفتاح الديبج، ومفتاح الديبج بيتولّد جديد على كل
    // ماكينة وكل رنر من رنرات GitHub — يعني كل نسخة كانت بمفتاح مختلف،
    // والأندرويد بيرفض ينصّب نسخة فوق تطبيق موقّع بمفتاح تاني
    // (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`)، فالتحديث من جوه اللعبة كان
    // بيقول «اتعمل» والتطبيق بيفضل زي ما هو.
    //
    // الملف بييجي من secret في الوركفلو (`KEYSTORE_BASE64` بيتفك هنا)،
    // والباسوردات من متغيرات البيئة. لو الملف مش موجود (بناء محلي من غير
    // المفتاح) بنرجع للديبج عشان `flutter run --release` يفضل شغال.
    val keystorePath = System.getenv("KEYSTORE_PATH") ?: "upload-keystore.jks"
    val keystoreFile = file(keystorePath)
    signingConfigs {
        if (keystoreFile.exists()) {
            create("release") {
                storeFile = keystoreFile
                storePassword = System.getenv("STORE_PASSWORD")
                keyAlias = System.getenv("KEY_ALIAS")
                keyPassword = System.getenv("KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystoreFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                // تحذير واضح بدل ما يعدي بصمت: نسخة موقّعة بالديبج مش هتحدّث
                // نسخة موقّعة بمفتاح الريليز.
                logger.warn("KEYSTORE: مفيش keystore ريليز — البناء هيطلع موقّع بالديبج ومش هيعمل أبديت.")
                signingConfigs.getByName("debug")
            }
            // R8 needs more memory than this build machine has, so the release
            // APK is built without shrinking. Turn both back on for a store
            // build on a normal machine.
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
