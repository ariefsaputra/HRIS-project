import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Kunci rilis disimpan di luar source control; lihat mobile/README.md.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) {
        file.inputStream().use { load(it) }
    }
}

android {
    namespace = "com.aufanajah.absensi"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.aufanajah.absensi"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (!keyProperties.isEmpty) {
            create("release") {
                storeFile = rootProject.file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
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

// Cegah rilis yang ditandatangani kunci debug atau mengarah ke server lokal.
gradle.taskGraph.whenReady {
    val buildsRelease = allTasks.any {
        it.project == project && Regex("(assemble|bundle|package)Release").matches(it.name)
    }
    if (buildsRelease) {
        if (keyProperties.isEmpty) {
            throw GradleException("Rilis butuh android/key.properties. Lihat mobile/README.md.")
        }
        val apiBaseUrl = (project.findProperty("dart-defines") as String?).orEmpty()
            .split(",")
            .filter { it.isNotEmpty() }
            .map { String(Base64.getDecoder().decode(it)) }
            .firstOrNull { it.startsWith("API_BASE_URL=") }
            ?.substringAfter("=")
            .orEmpty()
        if (!apiBaseUrl.startsWith("https://")) {
            throw GradleException("Rilis butuh --dart-define=API_BASE_URL=https://ALAMAT_API/api/v1.")
        }
    }
}
