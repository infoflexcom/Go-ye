// A Kotlin script cannot resolve `java.util.Properties` from the default imports
// Gradle provides (that is a Groovy-script habit); the import is required here.
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Phase 5.5: release signing.
//
// Play will not accept an artifact signed with a debug key, and a debug key is
// also not acceptable for internal testing — two engineers' debug keys differ, so
// an update cannot be installed over the previous build.
//
// The keystore is NOT in the repository (android/.gitignore already excludes
// *.keystore and key.properties). CI materialises `android/key.properties` and
// `android/app/release.keystore` from repository secrets; a local build without
// them falls back to the debug key and says so loudly, so `flutter build apk
// --release` keeps working on a fresh checkout.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.infoflex.goye"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.infoflex.goye"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Phase 6.3 pins the floor instead of inheriting it. `flutter.minSdkVersion`
        // tracks whatever the Flutter SDK currently defaults to, so an SDK bump
        // silently raised the minimum Android version — and the phones this
        // product exists for are exactly the ones that get left behind. 24 is
        // Android 7.0, the documented floor (docs/INSTALL_ANDROID.md, A-2).
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Phase 5.4 note: an earlier version of this file declared a `lowend` product
    // flavour (a separate application id, so a 2 GB build could sit beside a normal
    // one on a test phone). It was removed because declaring *any* flavour makes
    // `flutter build apk` fail unless `--flavor` is passed — which broke the Android
    // debug build that every other gate depends on. The 2 GB question is answered by
    // the emulator profile (`ram-size: 2048`, API 30, `android-lowend.yml`), which
    // needed no flavour at all, and the layout is answered by the widget suite.

    buildTypes {
        release {
            // Signed with the real key in CI and on any machine that has one. The
            // debug fallback exists so a fresh checkout can still build a release
            // APK to test; `tools/verify_android_release.py` refuses a debug-signed
            // artifact so this fallback can never reach a pilot by accident.
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                logger.lifecycle("WARNING: no android/key.properties — release build is debug-signed and must NOT ship")
                signingConfigs.getByName("debug")
            }
            // Minification is OFF on purpose, for now.
            //
            // It would shrink the artifact, and Phase 5.4 is about a 2 GB phone —
            // but R8 renames the Dart/Kotlin symbols that appear in the stack
            // traces Phase 5.3 now uploads, and without a mapping file uploaded
            // alongside them (a Sentry release job this build does not have yet)
            // every crash report would arrive unreadable. A pilot that cannot read
            // its crashes has no 99.5% target to measure. Turning this on is a
            // Phase 6 task: R8 + `mapping.txt` upload together, never one alone.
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
