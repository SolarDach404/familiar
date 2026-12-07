import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "fr.familiar.perso.budget"
    // flutter_local_notifications 23 et androidx.core 1.19 exigent l'API 37.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Même identifiant pour les deux versions : on peut passer de « offline » à « online »
        // (et inversement) en gardant ses données, à condition de signer avec la même clé.
        applicationId = "fr.familiar.perso.budget"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Deux versions : « offline » (par défaut, AUCUNE permission Internet)
    // et « online » (Internet seulement pour les taux de change BCE, désactivé par défaut).
    flavorDimensions += "reseau"
    productFlavors {
        create("offline") {
            dimension = "reseau"
            isDefault = true
        }
        create("online") {
            dimension = "reseau"
            versionNameSuffix = "-online"
        }
    }

    // Clé de signature locale : android/key.properties (jamais dans Git).
    val keyProps = Properties()
    val keyFile = rootProject.file("key.properties")
    if (keyFile.exists()) keyFile.inputStream().use { keyProps.load(it) }
    signingConfigs {
        if (keyFile.exists()) {
            create("release") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Sans key.properties la tâche assemble*Release s'arrête (voir plus bas) :
            // un APK signé en debug ne pourrait pas être mis à jour par la vraie version sans tout effacer.
            signingConfig = if (keyFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }

    tasks.configureEach {
        if (name.startsWith("assemble") && name.endsWith("Release") && !keyFile.exists()) {
            doFirst {
                throw GradleException(
                    "android/key.properties absent : remets la clé de signature (voir README § 6) avant de compiler une version release."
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Thème AppCompat demandé par l'invite d'empreinte (local_auth) sur les vieux Android.
    implementation("androidx.appcompat:appcompat:1.7.0")
}
