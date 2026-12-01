plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.dolabi.app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        applicationId = "com.dolabi.app"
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

    val uploadStoreFile = System.getenv("DOLABI_UPLOAD_STORE_FILE")
    val uploadStorePassword = System.getenv("DOLABI_UPLOAD_STORE_PASSWORD")
    val uploadKeyAlias = System.getenv("DOLABI_UPLOAD_KEY_ALIAS")
    val uploadKeyPassword = System.getenv("DOLABI_UPLOAD_KEY_PASSWORD")
    val uploadSigningValues = listOf(
        uploadStoreFile,
        uploadStorePassword,
        uploadKeyAlias,
        uploadKeyPassword,
    )
    val hasAnyUploadSigningValue = uploadSigningValues.any { !it.isNullOrBlank() }
    val hasCompleteUploadSigningValues =
        uploadSigningValues.all { !it.isNullOrBlank() }

    if (hasAnyUploadSigningValue && !hasCompleteUploadSigningValues) {
        throw GradleException(
            "Owner upload signing requires all DOLABI_UPLOAD_* environment variables.",
        )
    }

    if (hasCompleteUploadSigningValues) {
        signingConfigs.create("ownerUpload") {
            storeFile = file(uploadStoreFile!!)
            storePassword = uploadStorePassword
            keyAlias = uploadKeyAlias
            keyPassword = uploadKeyPassword
        }
    }

    buildTypes {
        release {
            if (hasCompleteUploadSigningValues) {
                signingConfig = signingConfigs.getByName("ownerUpload")
            }
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11
    }
}

flutter {
    source = "../.."
}
