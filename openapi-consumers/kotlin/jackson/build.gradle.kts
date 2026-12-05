plugins { kotlin("jvm") }

dependencies {
    implementation("com.fasterxml.jackson.core:jackson-databind:2.20.1")
    implementation("com.fasterxml.jackson.module:jackson-module-kotlin:2.20.1")
    implementation("com.fasterxml.jackson.datatype:jackson-datatype-jsr310:2.20.1")
    implementation("jakarta.validation:jakarta.validation-api:3.1.1")
}

kotlin { jvmToolchain(17) }
