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
val keystoreProperties = java.util.Properties()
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
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    /**
     * Phase 5.4: a build that behaves like the phone a soul-winner actually owns.
     *
     * The pilot's target devices are 2 GB RAM Androids, and a build that has only
     * ever run on a 12 GB emulator tells you nothing about them. The flavour gives
     * the usability pass a distinct install (its own application id, so it can sit
     * on a test phone beside a normal build) and a distinct version name, so a
     * report from that phone is identifiable.
     *
     * What it deliberately does NOT do: request a large heap. The manifest sets no
     * `android:largeHeap`, which means the process lives inside the same heap limit
     * it will have in the field — a build that needs a large heap on a 2 GB device
     * is a build the OS kills.
     *
     * There is no behavioural difference between the flavours. That is the point:
     * the usability pass runs the SAME code under the target device's constraints,
     * so a bug found there is a bug in what ships.
     *
     *   flutter build apk --release --flavor lowend
     *
     * The emulator gate uses `standard`.
     */
    flavorDimensions += "device"
    productFlavors {
        create("standard") {
            dimension = "device"
            // The default build, used by the emulator gate.
            applicationIdSuffix = ""
        }
        create("lowend") {
            dimension = "device"
            applicationIdSuffix = ".lowend"
            // A separate id so both can sit on one test phone side by side.
            versionNameSuffix = "-lowend"
        }
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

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
