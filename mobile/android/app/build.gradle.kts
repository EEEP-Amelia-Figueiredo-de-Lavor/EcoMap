import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Chaves e senhas nunca ficam no repositório: vêm do local.properties
// (ignorado pelo Git) ou de variáveis de ambiente (CI).
val localProperties = Properties().apply {
    val file = rootProject.file("local.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

fun secret(name: String): String? =
    System.getenv(name)?.takeIf { it.isNotBlank() } ?: localProperties.getProperty(name)?.takeIf { it.isNotBlank() }

android {
    namespace = "br.com.ecomap.ecomap"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "br.com.ecomap.ecomap"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Chave do Maps SDK for Android (restrita ao pacote + SHA-1 no Google Cloud).
        manifestPlaceholders["MAPS_API_KEY"] = secret("MAPS_API_KEY") ?: ""
    }

    // O lintVital do release quebra dentro do próprio lint (image_picker_android).
    // A análise do código continua no CI, com "flutter analyze".
    lint {
        checkReleaseBuilds = false
    }

    signingConfigs {
        create("release") {
            val storePath = secret("ECOMAP_KEYSTORE_PATH")
            if (storePath != null) {
                storeFile = file(storePath)
                storePassword = secret("ECOMAP_KEYSTORE_PASSWORD")
                keyAlias = secret("ECOMAP_KEY_ALIAS")
                keyPassword = secret("ECOMAP_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Sem keystore configurada (build local), usa a chave de debug para
            // que `flutter run --release` funcione. A Release oficial exige a keystore.
            signingConfig = if (secret("ECOMAP_KEYSTORE_PATH") != null) {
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
