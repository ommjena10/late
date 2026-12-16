package com.campus.hostel;

import com.campus.hostel.dto.AdminDtos;
import com.campus.hostel.dto.AuthDtos;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class AdminReportsAndEmergencyTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    private String tokenFor(String id) throws Exception {
        MvcResult r = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(new AuthDtos.LoginRequest(id, "Password@123", "test"))))
                .andExpect(status().isOk())
                .andReturn();
        return objectMapper.readTree(r.getResponse().getContentAsString()).get("accessToken").asText();
    }

    @Test
    void attendanceReportsAndCsvExportsWorkForStaff() throws Exception {
        String sureshToken = tokenFor("WD-07");
        String adminToken = tokenFor("SA-001");

        MvcResult hostelsRes = mockMvc.perform(get("/api/v1/hostels")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken))
                .andExpect(status().isOk())
                .andReturn();
        Long sunriseId = null;
        for (JsonNode h : objectMapper.readTree(hostelsRes.getResponse().getContentAsString())) {
            if ("Sunrise Hostel".equals(h.get("name").asText())) {
                sunriseId = h.get("id").asLong();
                break;
            }
        }
        assertThat(sunriseId).isNotNull();

        for (String view : new String[]{"room", "hostel", "student"}) {
            mockMvc.perform(get("/api/v1/attendance/reports?hostelId=" + sunriseId + "&view=" + view)
                            .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken))
                    .andExpect(status().isOk());
        }

        MvcResult attCsv = mockMvc.perform(get("/api/v1/attendance/reports/export?hostelId=" + sunriseId + "&view=room")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken))
                .andExpect(status().isOk())
                .andExpect(header().string(HttpHeaders.CONTENT_DISPOSITION, org.hamcrest.Matchers.containsString("attendance-report.csv")))
                .andReturn();
        assertThat(attCsv.getResponse().getContentAsString()).contains("Present");

        mockMvc.perform(get("/api/v1/reports/overview")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.hostels").isArray());

        MvcResult repCsv = mockMvc.perform(get("/api/v1/reports/export")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn();
        assertThat(repCsv.getResponse().getContentAsString()).isNotBlank();

        MvcResult auditCsv = mockMvc.perform(get("/api/v1/admin/audit-logs/export")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn();
        assertThat(auditCsv.getResponse().getContentAsString()).contains("Actor");
    }

    @Test
    void emergencyAlertSettingsUpdateAndJwtKeyRotation() throws Exception {
        String adminToken = tokenFor("SA-001");
        String sureshToken = tokenFor("WD-07");

        // Dispatch emergency alert for hostel 1
        AdminDtos.EmergencyAlertRequest alertReq = new AdminDtos.EmergencyAlertRequest(
                "Fire drill alert", "Assemble in main courtyard immediately.", 1L);
        mockMvc.perform(post("/api/v1/notifications/emergency-alert")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(alertReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.message").value("Emergency alert dispatched"));

        // Non-super-admin cannot update settings
        AdminDtos.UpdateSettingsRequest settingsReq = new AdminDtos.UpdateSettingsRequest(6, 22, 15, 10, true, false);
        mockMvc.perform(put("/api/v1/admin/settings")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(settingsReq)))
                .andExpect(status().isForbidden());

        // Super admin updates settings
        mockMvc.perform(put("/api/v1/admin/settings")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(settingsReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.lateEntryMonthlyLimit").value(6))
                .andExpect(jsonPath("$.curfewMinute").value(15));

        // Restore default limit of 5
        mockMvc.perform(put("/api/v1/admin/settings")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(new AdminDtos.UpdateSettingsRequest(5, 22, 0, 10, true, false))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.lateEntryMonthlyLimit").value(5));

        // Rotate JWT signing key & verify old token continues working within overlap window
        MvcResult rotRes = mockMvc.perform(post("/api/v1/admin/security/jwt/rotate")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode rot = objectMapper.readTree(rotRes.getResponse().getContentAsString());
        assertThat(rot.get("keyVersion").asInt()).isGreaterThanOrEqualTo(2);

        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value("SA-001"));
    }
}
