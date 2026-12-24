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
}
subprojects {
    project.evaluationDependsOn(":app")
}

// FVP 默认从 SourceForge nightly 拉取 mdk-sdk-android.7z；这里固定到
// mdk-sdk v0.41.0 的 GitHub Release 资产并校验 SHA-256。
// 参考 FVP cmake/deps.cmake：FVP_DEPS_URL 是目录前缀，文件名由
// FVP_DEPS_ARCHIVE（默认 mdk-sdk-android.7z）追加。
subprojects {
    if (name == "fvp") {
        plugins.withId("com.android.library") {
            extensions.configure<com.android.build.gradle.LibraryExtension>("android") {
                defaultConfig {
                    externalNativeBuild {
                        cmake {
                            arguments.addAll(
                                listOf(
                                    "-DFVP_DEPS_URL=https://github.com/wang-bin/mdk-sdk/releases/download/v0.41.0",
                                    "-DFVP_DEPS_ARCHIVE=mdk-sdk-android.7z",
                                    "-DFVP_DEPS_SHA256=4e75c5bf59be2ad9c29765ed1032505fd7a745a9687cc0ed593f1b2f7b12b3f9",
                                ),
                            )
                        }
                    }
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
