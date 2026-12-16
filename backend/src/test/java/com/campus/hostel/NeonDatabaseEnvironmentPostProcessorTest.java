package com.campus.hostel;

import com.campus.hostel.config.NeonDatabaseEnvironmentPostProcessor;
import com.campus.hostel.config.NeonDatabaseEnvironmentPostProcessor.ParsedJdbc;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.boot.SpringApplication;
import org.springframework.core.env.MapPropertySource;
import org.springframework.mock.env.MockEnvironment;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

class NeonDatabaseEnvironmentPostProcessorTest {

    private final NeonDatabaseEnvironmentPostProcessor postProcessor = new NeonDatabaseEnvironmentPostProcessor();

    @Test
    void parsesPooledAndUnpooledUrlsPreservingEncodedSymbols() {
        ParsedJdbc pooled = NeonDatabaseEnvironmentPostProcessor.parsePostgresUrl(
                "postgresql://neondb_owner:pass%2Bword%401@ep-example-pooler.ap-southeast-1.aws.neon.tech/neondb?channel_binding=require&sslmode=require",
                true
        );
        assertThat(pooled.jdbcUrl()).isEqualTo(
                "jdbc:postgresql://ep-example-pooler.ap-southeast-1.aws.neon.tech/neondb?channelBinding=require&sslmode=require&reWriteBatchedInserts=true&prepareThreshold=0"
        );
        assertThat(pooled.username()).isEqualTo("neondb_owner");
        assertThat(pooled.password()).isEqualTo("pass+word@1");

        ParsedJdbc direct = NeonDatabaseEnvironmentPostProcessor.parsePostgresUrl(
                "postgresql://neondb_owner:secret@ep-example.ap-southeast-1.aws.neon.tech/neondb?sslmode=require",
                false
        );
        assertThat(direct.jdbcUrl()).isEqualTo(
                "jdbc:postgresql://ep-example.ap-southeast-1.aws.neon.tech/neondb?sslmode=require&reWriteBatchedInserts=true"
        );
    }

    @Test
    void populatesPooledDatasourceAndDirectFlywayFromEnvironment() {
        MockEnvironment env = new MockEnvironment();
        env.setProperty("DATABASE_URL", "postgresql://u1:p1@ep-abc-pooler.aws.neon.tech/neondb?sslmode=require");
        env.setProperty("DATABASE_URL_UNPOOLED", "postgresql://u1:p1@ep-abc.aws.neon.tech/neondb?sslmode=require");

        postProcessor.postProcessEnvironment(env, new SpringApplication(HostelApplication.class));

        assertThat(env.getProperty("spring.datasource.url")).contains("ep-abc-pooler.aws.neon.tech/neondb");
        assertThat(env.getProperty("spring.datasource.url")).contains("prepareThreshold=0");
        assertThat(env.getProperty("spring.datasource.username")).isEqualTo("u1");
        assertThat(env.getProperty("spring.datasource.password")).isEqualTo("p1");

        assertThat(env.getProperty("spring.flyway.url")).contains("ep-abc.aws.neon.tech/neondb");
        assertThat(env.getProperty("spring.flyway.url")).doesNotContain("prepareThreshold");
        assertThat(env.getProperty("spring.flyway.user")).isEqualTo("u1");
        assertThat(env.getProperty("spring.flyway.password")).isEqualTo("p1");
    }

    @Test
    void respectsTestProfileAndExplicitSystemOverrides(@TempDir Path tempDir) throws Exception {
        Path envFile = tempDir.resolve(".env");
        Path localEnvFile = tempDir.resolve(".env.local");
        Files.writeString(envFile, "DATABASE_URL=\"postgresql://from_env:s1@h1/db\"\nOTHER_KEY=from_env\n");
        Files.writeString(localEnvFile, "DATABASE_URL=\"postgresql://from_local:s2@h2/db\"\n");

        MockEnvironment env = new MockEnvironment();
        env.getPropertySources().addFirst(new MapPropertySource("systemEnvironment", Map.of("OTHER_KEY", "from_os")));

        Map<String, Object> loaded = NeonDatabaseEnvironmentPostProcessor.loadDotenvValues(
                env, List.of(envFile, localEnvFile)
        );
        assertThat(loaded).containsEntry("DATABASE_URL", "postgresql://from_local:s2@h2/db");
        assertThat(loaded).doesNotContainKey("OTHER_KEY");

        MockEnvironment testEnv = new MockEnvironment();
        testEnv.setActiveProfiles("test");
        testEnv.setProperty("DATABASE_URL", "postgresql://u:p@ep-abc-pooler.aws.neon.tech/neondb");
        postProcessor.postProcessEnvironment(testEnv, new SpringApplication(HostelApplication.class));
        assertThat(testEnv.getProperty("spring.datasource.url")).isNull();
    }
}
