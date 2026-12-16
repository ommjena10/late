package com.campus.hostel.config;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.Ordered;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.env.Profiles;
import org.springframework.core.env.PropertySource;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.StringJoiner;

/**
 * Loads local {@code .env} / {@code .env.local} files (when variables are not already exported in
 * the OS environment) and translates Neon libpq connection strings ({@code DATABASE_URL} and
 * {@code DATABASE_URL_UNPOOLED}) into Spring Boot JDBC properties:
 * <ul>
 *     <li>{@code spring.datasource.*} uses the pooled {@code DATABASE_URL} ({@code -pooler}) with
 *     PgBouncer-safe JDBC flags.</li>
 *     <li>{@code spring.flyway.*} uses {@code DATABASE_URL_UNPOOLED} (direct compute connection)
 *     so schema migrations never run through PgBouncer.</li>
 * </ul>
 */
public class NeonDatabaseEnvironmentPostProcessor implements EnvironmentPostProcessor, Ordered {

    static final int ORDER = Ordered.HIGHEST_PRECEDENCE + 20;
    private static final String DOTENV_PROPERTY_SOURCE = "neonDotenv";
    private static final String NEON_DATASOURCE_SOURCE = "neonResolvedDatasource";

    @Override
    public int getOrder() {
        return ORDER;
    }

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        if (environment.acceptsProfiles(Profiles.of("test"))) {
            return;
        }

        Map<String, Object> dotenvValues = loadDotenvValues(environment, defaultCandidateDotenvFiles());
        if (!dotenvValues.isEmpty()) {
            addAfterSystemEnvironment(environment, new MapPropertySource(DOTENV_PROPERTY_SOURCE, dotenvValues));
        }

        if (hasExplicitDatasourceOverride(environment)) {
            return;
        }

        String pooledUrl = trimToNull(environment.getProperty("DATABASE_URL"));
        if (pooledUrl == null) {
            return;
        }

        boolean isPoolerHost = pooledUrl.contains("-pooler");
        ParsedJdbc appJdbc = parsePostgresUrl(pooledUrl, isPoolerHost);
        Map<String, Object> resolved = new LinkedHashMap<>();
        resolved.put("spring.datasource.url", appJdbc.jdbcUrl());
        if (appJdbc.username() != null) {
            resolved.put("spring.datasource.username", appJdbc.username());
        }
        if (appJdbc.password() != null) {
            resolved.put("spring.datasource.password", appJdbc.password());
        }

        String directUrl = firstNonBlank(
                environment.getProperty("DATABASE_URL_UNPOOLED"),
                environment.getProperty("DIRECT_URL")
        );
        if (directUrl == null && isPoolerHost) {
            directUrl = pooledUrl.replace("-pooler.", ".");
        }
        if (directUrl != null && !hasExplicitFlywayOverride(environment)) {
            ParsedJdbc flywayJdbc = parsePostgresUrl(directUrl, false);
            resolved.put("spring.flyway.url", flywayJdbc.jdbcUrl());
            if (flywayJdbc.username() != null) {
                resolved.put("spring.flyway.user", flywayJdbc.username());
            }
            if (flywayJdbc.password() != null) {
                resolved.put("spring.flyway.password", flywayJdbc.password());
            }
        }

        environment.getPropertySources().addFirst(new MapPropertySource(NEON_DATASOURCE_SOURCE, resolved));
    }

    static List<Path> defaultCandidateDotenvFiles() {
        return List.of(
                Path.of("..", ".env"),
                Path.of("..", ".env.local"),
                Path.of(".env"),
                Path.of(".env.local")
        );
    }

    public static Map<String, Object> loadDotenvValues(ConfigurableEnvironment environment, List<Path> filesInAscendingPriority) {
        Map<String, Object> collected = new LinkedHashMap<>();
        for (Path path : filesInAscendingPriority) {
            if (!Files.isRegularFile(path)) {
                continue;
            }
            try {
                for (String rawLine : Files.readAllLines(path, StandardCharsets.UTF_8)) {
                    Map.Entry<String, String> entry = parseDotenvLine(rawLine);
                    if (entry == null) {
                        continue;
                    }
                    String key = entry.getKey();
                    if (hasHigherPriorityProperty(environment, key)) {
                        continue;
                    }
                    collected.put(key, entry.getValue());
                }
            } catch (IOException ignored) {
                // Ignore unreadable local dotenv files; explicit environment variables still apply.
            }
        }
        return collected;
    }

    static Map.Entry<String, String> parseDotenvLine(String rawLine) {
        if (rawLine == null) {
            return null;
        }
        String line = rawLine.trim();
        if (line.isEmpty() || line.startsWith("#")) {
            return null;
        }
        if (line.startsWith("export ")) {
            line = line.substring("export ".length()).trim();
        }
        int eqIdx = line.indexOf('=');
        if (eqIdx <= 0) {
            return null;
        }
        String key = line.substring(0, eqIdx).trim();
        if (!key.matches("[A-Za-z_][A-Za-z0-9_]*")) {
            return null;
        }
        String val = line.substring(eqIdx + 1).trim();
        if (val.length() >= 2 && ((val.startsWith("\"") && val.endsWith("\""))
                || (val.startsWith("'") && val.endsWith("'")))) {
            val = val.substring(1, val.length() - 1);
        }
        return Map.entry(key, val);
    }

    public static ParsedJdbc parsePostgresUrl(String rawUrl, boolean pooled) {
        String trimmed = trimToNull(rawUrl);
        if (trimmed == null) {
            throw new IllegalArgumentException("Postgres connection string cannot be blank");
        }
        if (trimmed.startsWith("jdbc:postgresql://")) {
            return new ParsedJdbc(trimmed, null, null);
        }

        String normalized = trimmed.startsWith("postgres://")
                ? "postgresql://" + trimmed.substring("postgres://".length())
                : trimmed;
        URI uri = URI.create(normalized);
        if (!"postgresql".equalsIgnoreCase(uri.getScheme())) {
            throw new IllegalArgumentException("Unsupported DATABASE_URL scheme: " + uri.getScheme());
        }
        String host = uri.getHost();
        if (host == null || host.isBlank()) {
            throw new IllegalArgumentException("DATABASE_URL is missing host");
        }
        String rawPath = uri.getRawPath();
        String database = rawPath == null ? "" : rawPath.replaceFirst("^/", "");
        if (database.isBlank()) {
            throw new IllegalArgumentException("DATABASE_URL is missing database name");
        }

        String username = null;
        String password = null;
        String rawUserInfo = uri.getRawUserInfo();
        if (rawUserInfo != null && !rawUserInfo.isEmpty()) {
            int colon = rawUserInfo.indexOf(':');
            if (colon >= 0) {
                username = percentDecode(rawUserInfo.substring(0, colon));
                password = percentDecode(rawUserInfo.substring(colon + 1));
            } else {
                username = percentDecode(rawUserInfo);
            }
        }

        Map<String, String> params = new LinkedHashMap<>();
        String rawQuery = uri.getRawQuery();
        if (rawQuery != null && !rawQuery.isEmpty()) {
            for (String pair : rawQuery.split("&")) {
                if (pair.isEmpty()) {
                    continue;
                }
                int eq = pair.indexOf('=');
                String k = eq >= 0 ? percentDecode(pair.substring(0, eq)) : percentDecode(pair);
                String v = eq >= 0 ? percentDecode(pair.substring(eq + 1)) : "";
                if ("channel_binding".equals(k)) {
                    params.put("channelBinding", v);
                } else {
                    params.put(k, v);
                }
            }
        }

        params.putIfAbsent("sslmode", "require");
        params.putIfAbsent("reWriteBatchedInserts", "true");
        if (pooled) {
            params.putIfAbsent("prepareThreshold", "0");
        }

        StringBuilder jdbc = new StringBuilder("jdbc:postgresql://").append(host);
        if (uri.getPort() > 0) {
            jdbc.append(':').append(uri.getPort());
        }
        jdbc.append('/').append(database);

        if (!params.isEmpty()) {
            StringJoiner sj = new StringJoiner("&", "?", "");
            for (Map.Entry<String, String> p : params.entrySet()) {
                sj.add(p.getKey() + "=" + p.getValue());
            }
            jdbc.append(sj);
        }

        return new ParsedJdbc(jdbc.toString(), username, password);
    }

    private static boolean hasExplicitDatasourceOverride(ConfigurableEnvironment environment) {
        if (hasSystemOverride(environment, "spring.datasource.url", "SPRING_DATASOURCE_URL")) {
            return true;
        }
        String current = environment.getProperty("spring.datasource.url");
        return current != null && current.startsWith("jdbc:h2:");
    }

    private static boolean hasExplicitFlywayOverride(ConfigurableEnvironment environment) {
        return hasSystemOverride(environment, "spring.flyway.url", "SPRING_FLYWAY_URL");
    }

    private static boolean hasSystemOverride(ConfigurableEnvironment environment, String propKey, String envKey) {
        return hasHigherPriorityProperty(environment, propKey) || hasHigherPriorityProperty(environment, envKey);
    }

    private static boolean hasHigherPriorityProperty(ConfigurableEnvironment environment, String key) {
        for (String sourceName : List.of("systemProperties", "systemEnvironment")) {
            PropertySource<?> source = environment.getPropertySources().get(sourceName);
            if (source != null && source.containsProperty(key)) {
                return true;
            }
        }
        return false;
    }

    private static void addAfterSystemEnvironment(ConfigurableEnvironment environment, MapPropertySource source) {
        if (environment.getPropertySources().contains("systemEnvironment")) {
            environment.getPropertySources().addAfter("systemEnvironment", source);
        } else {
            environment.getPropertySources().addLast(source);
        }
    }

    private static String percentDecode(String input) {
        if (input == null || input.indexOf('%') < 0) {
            return input;
        }
        ByteArrayOutputStream bytes = new ByteArrayOutputStream(input.length());
        for (int i = 0; i < input.length(); i++) {
            char c = input.charAt(i);
            if (c == '%' && i + 2 < input.length()) {
                int hi = Character.digit(input.charAt(i + 1), 16);
                int lo = Character.digit(input.charAt(i + 2), 16);
                if (hi >= 0 && lo >= 0) {
                    bytes.write((hi << 4) | lo);
                    i += 2;
                    continue;
                }
            }
            byte[] utf8 = String.valueOf(c).getBytes(StandardCharsets.UTF_8);
            bytes.writeBytes(utf8);
        }
        return bytes.toString(StandardCharsets.UTF_8);
    }

    private static String firstNonBlank(String a, String b) {
        String cleanA = trimToNull(a);
        return cleanA != null ? cleanA : trimToNull(b);
    }

    private static String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    public record ParsedJdbc(String jdbcUrl, String username, String password) {
    }
}
