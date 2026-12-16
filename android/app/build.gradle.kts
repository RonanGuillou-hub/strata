import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // T-13 : Firebase et Crashlytics. La configuration Firebase (google-services.json) n'est que dans src/release/ :
    // « Strata dev » et « Strata profil » n'ont pas de Firebase, rien n'en part (CA-3).
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
}

googleServices {
    // Sans configuration pour dev et profil : un avertissement, pas une erreur.
    missingGoogleServicesStrategy = com.google.gms.googleservices.GoogleServicesPlugin.MissingGoogleServicesStrategy.WARN
}

// T-11 : la version d'usage réel (« Strata ») est signée par la clé de diffusion de Strata, décrite dans
// android/key.properties (hors du dépôt : storePassword, keyPassword, keyAlias, storeFile). Sans ce fichier, toute
// construction release s'arrête : jamais de repli sur la clé de débogage, qui empêcherait les mises à jour.
val proprietesCle = Properties()
val fichierProprietesCle = rootProject.file("key.properties")
if (fichierProprietesCle.exists()) {
    fichierProprietesCle.inputStream().use { proprietesCle.load(it) }
}

android {
    namespace = "fr.strata.strata"
    // 37 : exigé par flutter_local_notifications et androidx.core 1.19 (US-35) ; la cible reste celle de Flutter.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Notifications programmées (US-35, flutter_local_notifications) : désucrage des bibliothèques Java.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "fr.strata.strata"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 33 // Android 13 ou plus récent (DT-02)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        resValue("string", "app_name", "Strata")
        // US-79 CA-6 : l'entrée de Strata dans le menu de sélection des autres applications (US-55).
        resValue("string", "ajouter_dans", "Ajouter dans Strata")
        resValue("string", "importer_dans", "Importer dans Strata")
    }

    // T-04 CA-6 : les versions de développement et de profil s'installent à côté de la version d'usage réel, comme
    // des applications à part (« Strata dev », « Strata profil ») ; chacune a son propre espace, donc sa propre base.
    buildFeatures {
        resValues = true
    }

    signingConfigs {
        if (fichierProprietesCle.exists()) {
            create("diffusion") {
                storeFile = file(proprietesCle.getProperty("storeFile"))
                storePassword = proprietesCle.getProperty("storePassword")
                keyAlias = proprietesCle.getProperty("keyAlias")
                keyPassword = proprietesCle.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
            resValue("string", "app_name", "Strata dev")
            resValue("string", "ajouter_dans", "Ajouter dans Strata dev")
            resValue("string", "importer_dans", "Importer dans Strata dev")
        }
        // Construction profile (mesure des performances, flutter run --profile), créée par le plugin Flutter :
        // à part elle aussi, sinon elle s'installerait comme une mise à jour de « Strata », sur les vraies données.
        getByName("profile") {
            applicationIdSuffix = ".profile"
            resValue("string", "app_name", "Strata profil")
            resValue("string", "ajouter_dans", "Ajouter dans Strata profil")
            resValue("string", "importer_dans", "Importer dans Strata profil")
        }
        release {
            signingConfig = signingConfigs.findByName("diffusion")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// T-11 CA-1 : une construction release sans clé de diffusion s'arrête avec un message qui dit quoi faire.
gradle.taskGraph.whenReady {
    val release = allTasks.any { it.project == project && it.name.contains("Release") }
    if (release && !fichierProprietesCle.exists()) {
        throw GradleException(
            "Clé de diffusion absente : créez android/key.properties (voir le README, « Signer la version " +
                "d'usage réel »). Strata n'est jamais signée par la clé de débogage."
        )
    }
}
