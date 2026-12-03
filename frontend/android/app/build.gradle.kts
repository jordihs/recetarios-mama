import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing key (README: "Android signing"). key.properties is
// git-ignored; on CI the Release workflow writes it from repository secrets.
// Every release APK must carry this one key, or Android refuses to install it
// as an update ("the app was not installed").
val keyPropertiesFile = rootProject.file("key.properties")
val hasReleaseKey = keyPropertiesFile.exists()
val keyProperties = Properties().apply {
    if (hasReleaseKey) keyPropertiesFile.inputStream().use { load(it) }
}

android {
    namespace = "net.posteo.jordihernandez.recetarios"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "net.posteo.jordihernandez.recetarios"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Patrol end-to-end tests (frontend/patrol_test/).
        testInstrumentationRunner = "pl.leancode.patrol.PatrolJUnitRunner"
        // No clearPackageData: each test already runs on its own temp data
        // folder (integration_test/harness.dart), and clearing data between
        // tests made Android kill the next test's process as it started
        // ("remove task"), so the orchestrator dropped every other test.
    }

    testOptions {
        execution = "ANDROIDX_TEST_ORCHESTRATOR"
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Never fall back to the debug key: it differs per machine.
            if (hasReleaseKey) signingConfig = signingConfigs.getByName("release")
        }
    }
}

// Without the key, fail release packaging when it runs (not at configuration
// time, which would also break debug builds and the emulator tests).
if (!hasReleaseKey) {
    tasks.configureEach {
        if (name in listOf("packageRelease", "assembleRelease", "bundleRelease")) {
            doFirst {
                throw GradleException(
                    "Falta la clave de firma de Android: crea frontend/android/key.properties (ver README)",
                )
            }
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

dependencies {
    androidTestUtil("androidx.test:orchestrator:1.5.1")
}
