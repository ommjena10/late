package com.campus.hostel;

import com.campus.hostel.dto.AuthDtos;
import com.campus.hostel.domain.enums.RoleName;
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
class AuthAndSecurityIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    private JsonNode loginAs(String identifier, String password) throws Exception {
        MvcResult result = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(new AuthDtos.LoginRequest(identifier, password, "junit"))))
                .andExpect(status().isOk())
                .andReturn();
        return objectMapper.readTree(result.getResponse().getContentAsString());
    }

    @Test
    void healthAndPublicHostelsAreAccessible() throws Exception {
        mockMvc.perform(get("/api/v1/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"));

        mockMvc.perform(get("/api/v1/hostels/public"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].name").exists());
    }

    @Test
    void refreshTokenRotationAndReuseDetectionRevokeFamily() throws Exception {
        JsonNode login = loginAs("21CS101", "Password@123");
        String refresh1 = login.get("refreshToken").asText();

        MvcResult refreshRes = mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + refresh1 + "\"}"))
                .andExpect(status().isOk())
                .andReturn();
        String refresh2 = objectMapper.readTree(refreshRes.getResponse().getContentAsString())
                .get("refreshToken").asText();
        assertThat(refresh2).isNotEqualTo(refresh1);

        // Replaying already-rotated refresh1 must fail and revoke family (including refresh2)
        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + refresh1 + "\"}"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + refresh2 + "\"}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void jwtKeyRotationKeepsPreviousKidValidDuringOverlap() throws Exception {
        JsonNode adminLogin = loginAs("SA-001", "Password@123");
        String oldToken = adminLogin.get("accessToken").asText();

        MvcResult beforeRes = mockMvc.perform(get("/api/v1/admin/security/jwt/status")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + oldToken))
                .andExpect(status().isOk())
                .andReturn();
        int beforeVersion = objectMapper.readTree(beforeRes.getResponse().getContentAsString()).get("keyVersion").asInt();

        mockMvc.perform(post("/api/v1/admin/security/jwt/rotate")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + oldToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.keyVersion").value(beforeVersion + 1));

        // Old token signed with v1 must still authenticate during overlap window
        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + oldToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value("SA-001"));

        // New login signs with v2
        JsonNode newLogin = loginAs("SA-001", "Password@123");
        mockMvc.perform(get("/api/v1/auth/me")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + newLogin.get("accessToken").asText()))
                .andExpect(status().isOk());
    }

    @Test
    void coordinatorRegistrationRequiresClubNameAndApprovalByFacultyOrSuperAdmin() throws Exception {
        AuthDtos.RegisterRequest missingClub = new AuthDtos.RegisterRequest(
                RoleName.STUDENT_COORDINATOR, "Test Coord", "SC-9000", "coord9@college.edu",
                "Pine Hostel", null, "", "CSE", "2nd / 4", "", "Pass@123"
        );
        mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(missingClub)))
                .andExpect(status().isBadRequest());

        AuthDtos.RegisterRequest validReg = new AuthDtos.RegisterRequest(
                RoleName.STUDENT_COORDINATOR, "Test Coord", "SC-9000", "coord9@college.edu",
                "Pine Hostel", null, "", "CSE", "2nd / 4", "Chess Club", "Pass@123"
        );
        mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(validReg)))
                .andExpect(status().isCreated());

        // Cannot login before approval
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"identifier\":\"SC-9000\",\"password\":\"Pass@123\"}"))
                .andExpect(status().isForbidden());

        // Guard cannot approve
        String guardToken = loginAs("GD-03", "Password@123").get("accessToken").asText();
        mockMvc.perform(get("/api/v1/registrations?status=PENDING")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + guardToken))
                .andExpect(status().isForbidden());

        // Super Admin approves
        String adminToken = loginAs("SA-001", "Password@123").get("accessToken").asText();
        MvcResult regs = mockMvc.perform(get("/api/v1/registrations?status=PENDING")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode regList = objectMapper.readTree(regs.getResponse().getContentAsString());
        String regId = null;
        for (JsonNode n : regList) {
            if ("SC-9000".equals(n.get("code").asText())) {
                regId = n.get("id").asText();
                break;
            }
        }
        assertThat(regId).isNotNull();

        mockMvc.perform(patch("/api/v1/registrations/" + regId + "/approve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("APPROVED"));

        // Now coordinator can log in
        loginAs("SC-9000", "Pass@123");
    }
}
