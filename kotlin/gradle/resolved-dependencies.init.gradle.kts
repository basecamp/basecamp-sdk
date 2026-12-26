// Writes the Kotlin SDK's resolved JVM dependencies as gradle.lockfile files,
// for the Gradle dependency scan in .github/workflows/security.yml to give to
// osv-scanner. The SDK commits no lockfile, so the versions to scan are the
// ones Gradle resolves: each published module's runtime classpath (what an app
// gets) and test runtime classpath (what CI runs). Build plugins are not on
// them.
//
//   ./gradlew --init-script gradle/resolved-dependencies.init.gradle.kts \
//     -PresolvedDependenciesDir=<dir> writeResolvedDependencies
//
// Each module writes <dir>/<module>/gradle.lockfile, never into the checkout:
// the job's lockfile assertion holds that no dependency manifest changes. A
// dependency that fails to resolve, or a module that resolves no
// io.ktor:ktor-client-core, fails the task, so a scan can't pass for having
// been given a partial graph or nothing.

import org.gradle.api.artifacts.component.ModuleComponentIdentifier
import org.gradle.api.artifacts.result.ResolvedComponentResult
import org.gradle.api.artifacts.result.ResolvedDependencyResult
import org.gradle.api.artifacts.result.UnresolvedDependencyResult

val scannedConfigurations = mapOf(
    ":basecamp-sdk" to listOf("jvmRuntimeClasspath", "jvmTestRuntimeClasspath"),
    ":basecamp-sdk-cio" to listOf("jvmRuntimeClasspath", "jvmTestRuntimeClasspath"),
)

allprojects {
    val configurationNames = scannedConfigurations[path] ?: return@allprojects
    val moduleName = name
    tasks.register("writeResolvedDependencies") {
        val outputDir = providers.gradleProperty("resolvedDependenciesDir")
        val roots = configurationNames.associateWith { configurations.getByName(it).incoming.resolutionResult.rootComponent }
        doLast {
            val dir = outputDir.orNull ?: throw GradleException("pass -PresolvedDependenciesDir=<dir>")
            val modules = sortedMapOf<String, java.util.SortedSet<String>>()
            val unresolved = sortedSetOf<String>()
            for ((configuration, root) in roots) {
                val seen = mutableSetOf<ResolvedComponentResult>()
                val pending = ArrayDeque(listOf(root.get()))
                while (pending.isNotEmpty()) {
                    val component = pending.removeFirst()
                    if (!seen.add(component)) continue
                    val id = component.id
                    if (id is ModuleComponentIdentifier) {
                        modules.getOrPut("${id.group}:${id.module}:${id.version}") { sortedSetOf() }.add(configuration)
                    }
                    component.dependencies.forEach { dependency ->
                        when (dependency) {
                            is ResolvedDependencyResult -> pending.add(dependency.selected)
                            is UnresolvedDependencyResult -> unresolved.add("${dependency.attempted.displayName} ($configuration)")
                        }
                    }
                }
            }
            if (unresolved.isNotEmpty()) {
                throw GradleException("$moduleName left dependencies unresolved, so the scan would miss them: ${unresolved.joinToString(", ")}")
            }
            if (modules.keys.none { it.startsWith("io.ktor:ktor-client-core:") }) {
                throw GradleException("$moduleName resolved no io.ktor:ktor-client-core; the scan would check nothing")
            }
            val file = File(dir, "$moduleName/gradle.lockfile")
            file.parentFile.mkdirs()
            file.writeText(
                "# Resolved by kotlin/gradle/resolved-dependencies.init.gradle.kts; not committed.\n" +
                    modules.map { (coordinate, configurations) -> "$coordinate=${configurations.joinToString(",")}" }
                        .joinToString("\n") +
                    "\nempty=\n",
            )
            println("Wrote ${modules.size} resolved modules to $file")
        }
    }
}
