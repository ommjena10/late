package com.campus.hostel.config;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

@Component
@ConfigurationProperties(prefix = "app")
@Getter
@Setter
public class AppProperties {

    private Cors cors = new Cors();
    private Jwt jwt = new Jwt();
    private Barcode barcode = new Barcode();
    private Gate gate = new Gate();
    private RateLimit rateLimit = new RateLimit();
    private Seed seed = new Seed();
    private Bootstrap bootstrap = new Bootstrap();
    private Fcm fcm = new Fcm();

    @Getter
    @Setter
    public static class Cors {
        private String allowedOrigins = "*";
    }

    @Getter
    @Setter
    public static class Jwt {
        private String secret;
        private long accessExpirationMs = 900_000L;
        private long refreshExpirationMs = 2_592_000_000L;
        private long keyOverlapMinutes = 1440L;
    }

    @Getter
    @Setter
    public static class Barcode {
        private String hmacSecret;
    }

    @Getter
    @Setter
    public static class Gate {
        private int rapidBurstSeconds = 5;
        private int duplicateCooldownMinutes = 2;
    }

    @Getter
    @Setter
    public static class RateLimit {
        private int loginPerMinute = 30;
        private int apiPerMinute = 600;
    }

    @Getter
    @Setter
    public static class Seed {
        private boolean enabled = true;
    }

    @Getter
    @Setter
    public static class Bootstrap {
        private String adminEmail = "admin@college.edu";
        private String adminPassword = "Password@123";
        private String adminName = "Vikram Rao";
    }

    @Getter
    @Setter
    public static class Fcm {
        private boolean enabled = false;
        private String projectId = "";
    }
}
