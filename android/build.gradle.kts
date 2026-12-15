allprojects {
    repositories {
        google()
        mavenCentral()
    }
    configurations.all {
        resolutionStrategy.eachDependency {
            if (requested.group == "org.jetbrains.kotlin") {
                useVersion("2.0.21")
            }
        }
    }
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions {
            freeCompilerArgs.add("-Xskip-metadata-version-check")
        }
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
subprojects {
    project.evaluationDependsOn(":app")
}

// Ensure all plugin subprojects compile against SDK 36 (required by transitive
// plugins such as sqflite_android 2.4.2+3 which reference API 36 / BAKLAVA symbols).
subprojects {
    if (project.name != "app") {
        afterEvaluate {
            val extension = project.extensions.findByName("android")
            if (extension != null) {
                val android = extension as com.android.build.gradle.BaseExtension
                android.compileSdkVersion(36)
                android.defaultConfig {
                    targetSdk = 34
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
