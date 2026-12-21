import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProps = Properties().apply {
    val propsFile = rootProject.file("keystore.properties")
    if (propsFile.exists()) {
        propsFile.inputStream().use { load(it) }
    }
}

val releaseStorePath: String? = keystoreProps.getProperty("storeFile")
    ?.takeIf { it.isNotBlank() }
    ?: System.getenv("KNOCK_KEYSTORE_PATH")?.takeIf { it.isNotBlank() }
    ?: System.getenv("KNOCKIT_KEYSTORE_PATH")?.takeIf { it.isNotBlank() }
val releaseStorePassword: String? = keystoreProps.getProperty("storePassword")
    ?.takeIf { it.isNotBlank() }
    ?: System.getenv("KNOCK_KEYSTORE_PASSWORD")?.takeIf { it.isNotBlank() }
    ?: System.getenv("KNOCKIT_KEYSTORE_PASSWORD")?.takeIf { it.isNotBlank() }
val releaseKeyAlias: String? = keystoreProps.getProperty("keyAlias")
    ?.takeIf { it.isNotBlank() }
    ?: System.getenv("KNOCK_KEY_ALIAS")?.takeIf { it.isNotBlank() }
    ?: System.getenv("KNOCKIT_KEY_ALIAS")?.takeIf { it.isNotBlank() }
val releaseKeyPassword: String? = keystoreProps.getProperty("keyPassword")
    ?.takeIf { it.isNotBlank() }
    ?: System.getenv("KNOCK_KEY_PASSWORD")?.takeIf { it.isNotBlank() }
    ?: System.getenv("KNOCKIT_KEY_PASSWORD")?.takeIf { it.isNotBlank() }

val hasReleaseSigning: Boolean = releaseStorePath != null &&
    file(releaseStorePath).exists() &&
    releaseStorePassword != null &&
    releaseKeyAlias != null &&
    releaseKeyPassword != null

android {
    namespace = "edu.woxsen.knock"
    // permission_handler_android requires Android SDK 37+ at compile time.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "edu.woxsen.knock"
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

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseStorePath!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // Uses the permanent release keystore when configured (CI / keystore.properties),
            // falling back to debug keys only for local dev builds.
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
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
