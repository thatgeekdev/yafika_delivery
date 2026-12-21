import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Chave de assinatura para a Google Play. O ficheiro android/key.properties e o
// .jks NUNCA vão para o git (ver .gitignore). Passos em docs/PUBLICAR_NA_PLAY_STORE.md.
val keystoreFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystoreFile.exists()) {
    keystoreFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "mz.co.yafika.yafika_delivery"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // O applicationId e o nome de cada app estão nos productFlavors abaixo.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Duas apps no mesmo projecto, com identificadores diferentes para poderem
    // estar instaladas no mesmo telemóvel. Ver docs/APK_DE_TESTE.md.
    flavorDimensions += "app"
    productFlavors {
        create("cliente") {
            dimension = "app"
            applicationId = "mz.co.yafika.cliente"
            resValue("string", "app_name", "Yafika")
        }
        create("entregador") {
            dimension = "app"
            applicationId = "mz.co.yafika.entregador"
            resValue("string", "app_name", "Yafika Entregador")
        }
    }

    signingConfigs {
        if (keystoreFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystoreFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                // Sem android/key.properties: assina com a chave de debug, só para
                // `flutter run --release`. A Google Play recusa este resultado.
                logger.warn("android/key.properties não existe: release assinado com a chave de DEBUG.")
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}
