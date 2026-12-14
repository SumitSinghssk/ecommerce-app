allprojects {
    repositories {
        google()
        mavenCentral()
        // PhonePe's native SDK (phonepe_payment_sdk) is published here.
        maven { url = uri("https://phonepe.mycloudrepo.io/public/repositories/phonepe-intentsdk-android") }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// Some plugins hard-code an old compileSdk (phonepe_payment_sdk uses 31) that is
// lower than their own AndroidX dependencies need. Compile every Android plugin
// against at least API 36 (compileSdk only; it does not change minSdk/targetSdk).
subprojects {
    afterEvaluate {
        val android = extensions.findByName("android") ?: return@afterEvaluate
        val current = runCatching { android.javaClass.getMethod("getCompileSdk").invoke(android) as Int? }.getOrNull()
        if (current == null || current < 36) {
            android.javaClass.getMethod("compileSdkVersion", Int::class.javaPrimitiveType).invoke(android, 36)
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
