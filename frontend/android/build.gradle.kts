allprojects {
    repositories {
        google()
        mavenCentral()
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
    // Force all library plugins (e.g. keyboard_height_plugin) to use a compileSdk
    // that satisfies androidx.fragment:fragment:1.7.1+ requirement (>= 34).
    // afterEvaluate is required so this runs AFTER the plugin's own build file
    // has set its compileSdkVersion, allowing us to override it.
    afterEvaluate {
        // Only raise compileSdk — never lower it.
        // keyboard_height_plugin uses 31 (needs >= 34); sqflite_android uses 36 (for BAKLAVA).
        extensions.findByType<com.android.build.gradle.LibraryExtension>()?.apply {
            if ((compileSdk ?: 0) < 35) compileSdk = 35
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
