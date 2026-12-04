import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Signature de production. Les secrets ne sont JAMAIS dans le dépôt : ils viennent
// soit de `android/key.properties` (local, ignoré par git), soit de variables
// d'environnement (intégration continue). Voir docs/signature-android.md.
val proprietesCle = Properties().apply {
    val fichier = rootProject.file("key.properties")
    if (fichier.exists()) fichier.inputStream().use { load(it) }
}

fun secretSignature(propriete: String, variable: String): String? =
    (proprietesCle.getProperty(propriete) ?: System.getenv(variable))
        ?.takeIf { it.isNotBlank() }

val keystore = secretSignature("storeFile", "ANDROID_KEYSTORE_PATH")
val motDePasseKeystore = secretSignature("storePassword", "ANDROID_KEYSTORE_PASSWORD")
val aliasCle = secretSignature("keyAlias", "ANDROID_KEY_ALIAS")
val motDePasseCle = secretSignature("keyPassword", "ANDROID_KEY_PASSWORD")
val signatureProductionDisponible =
    keystore != null && motDePasseKeystore != null && aliasCle != null && motDePasseCle != null

android {
    namespace = "dev.dictasub.dictasub"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
            applicationId = "dev.dictasub.dictasub"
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
        if (signatureProductionDisponible) {
            create("production") {
                storeFile = file(keystore!!)
                storePassword = motDePasseKeystore
                keyAlias = aliasCle
                keyPassword = motDePasseCle
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (signatureProductionDisponible) {
                signingConfigs.getByName("production")
            } else {
                logger.warn(
                    "ATTENTION : aucune clé de production trouvée, l'APK release est signé " +
                        "avec la clé de débogage (inutilisable pour une diffusion)."
                )
                signingConfigs.getByName("debug")
            }
            // Réduction du code (R8) désactivée pour la V1 : media_kit et record
            // utilisent du code natif et de la réflexion, non vérifiés sur appareil.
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
