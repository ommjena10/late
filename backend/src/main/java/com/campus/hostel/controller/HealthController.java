package com.campus.hostel.controller;

import com.campus.hostel.dto.ApiResponse;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.Map;

@RestController
@RequestMapping("/api/health")
public class HealthController {

    @GetMapping
    public ApiResponse<Map<String, Object>> health() {
        return ApiResponse.ok("Service healthy", Map.of(
                "status", "UP",
                "serverTimeIst", ZonedDateTime.now(ZoneId.of("Asia/Kolkata")).toString()
        ));
    }
}
