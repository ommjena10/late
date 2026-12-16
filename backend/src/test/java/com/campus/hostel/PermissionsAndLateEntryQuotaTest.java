package com.campus.hostel;

import com.campus.hostel.domain.enums.PermissionType;
import com.campus.hostel.dto.AuthDtos;
import com.campus.hostel.dto.RequestDtos;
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

import java.time.LocalDate;
import java.time.LocalTime;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class PermissionsAndLateEntryQuotaTest {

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
    void permissionRoutingEnforcesHostelCoordinatorAndRejectsFaculty() throws Exception {
        String studentToken = tokenFor("21CS101"); // Aarav in Sunrise Hostel
        String sunriseCoordToken = tokenFor("SC-2026-01");
        String lotusCoordToken = tokenFor("SC-2026-03");
        String facultyToken = tokenFor("FA-0412");

        LocalDate tomorrow = LocalDate.now().plusDays(1);
        RequestDtos.CreatePermissionRequest create = new RequestDtos.CreatePermissionRequest(
                PermissionType.OUTING, tomorrow, tomorrow, null, null, "Going to book fair with team");

        MvcResult created = mockMvc.perform(post("/api/v1/permissions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + studentToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(create)))
                .andExpect(status().isCreated())
                .andReturn();
        String permId = objectMapper.readTree(created.getResponse().getContentAsString()).get("id").asText();

        // Faculty cannot approve student permissions
        mockMvc.perform(patch("/api/v1/permissions/" + permId + "/approve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + facultyToken))
                .andExpect(status().isForbidden());

        // Lotus coordinator cannot approve Sunrise student permission
        mockMvc.perform(patch("/api/v1/permissions/" + permId + "/approve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + lotusCoordToken))
                .andExpect(status().isForbidden());

        // Sunrise coordinator approves
        mockMvc.perform(patch("/api/v1/permissions/" + permId + "/approve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sunriseCoordToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"note\":\"Return before 9 PM\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("APPROVED"));
    }

    @Test
    void lateEntryMonthlyFiveLimitEmergencyOverrideAndCancellationRestoreWork() throws Exception {
        String priyaToken = tokenFor("21EC204"); // Priya starts with 0 used this month
        String facultyToken = tokenFor("FA-0412");
        String wardenToken = tokenFor("WD-07");
        LocalDate tomorrow = LocalDate.now().plusDays(1);

        String lastApprovedId = null;
        for (int i = 1; i <= 5; i++) {
            RequestDtos.CreateLateEntryRequest req = new RequestDtos.CreateLateEntryRequest(
                    tomorrow, LocalTime.of(22, 30), "10:30 PM",
                    "Late robotics lab experiment session #" + i, false, null);
            MvcResult res = mockMvc.perform(post("/api/v1/late-entries")
                            .header(HttpHeaders.AUTHORIZATION, "Bearer " + priyaToken)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(req)))
                    .andExpect(status().isCreated())
                    .andReturn();
            String id = objectMapper.readTree(res.getResponse().getContentAsString()).get("id").asText();

            mockMvc.perform(patch("/api/v1/late-entries/" + id + "/approve")
                            .header(HttpHeaders.AUTHORIZATION, "Bearer " + facultyToken))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.usedThisMonth").value(i));
            lastApprovedId = id;
        }

        // 6th normal request is blocked once 5 are approved
        RequestDtos.CreateLateEntryRequest sixth = new RequestDtos.CreateLateEntryRequest(
                tomorrow, LocalTime.of(22, 45), "10:45 PM",
                "Trying 6th late entry without override", false, null);
        mockMvc.perform(post("/api/v1/late-entries")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + priyaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(sixth)))
                .andExpect(status().isBadRequest());

        // Emergency override is allowed when approved by Faculty with mandatory reason
        RequestDtos.CreateLateEntryRequest overrideReq = new RequestDtos.CreateLateEntryRequest(
                tomorrow, LocalTime.of(23, 0), "11:00 PM",
                "Medical emergency follow-up at hospital", true, "Verified hospital slip");
        MvcResult ovRes = mockMvc.perform(post("/api/v1/late-entries")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + priyaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(overrideReq)))
                .andExpect(status().isCreated())
                .andReturn();
        String ovId = objectMapper.readTree(ovRes.getResponse().getContentAsString()).get("id").asText();

        mockMvc.perform(patch("/api/v1/late-entries/" + ovId + "/approve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + facultyToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"emergencyOverride\":true,\"overrideReason\":\"Hospital emergency verified\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.emergencyOverride").value(true));

        // Cancelling a future approved request by Faculty restores 1 quota slot
        mockMvc.perform(patch("/api/v1/late-entries/" + lastApprovedId + "/cancel")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + facultyToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CANCELLED"));

        MvcResult quotaRes = mockMvc.perform(get("/api/v1/late-entries/my-quota")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + priyaToken))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode quota = objectMapper.readTree(quotaRes.getResponse().getContentAsString());
        assertThat(quota.get("approvedCount").asInt()).isEqualTo(4);
        assertThat(quota.get("remaining").asInt()).isEqualTo(1);

        // Warden received alert notifications for approved late entries
        mockMvc.perform(get("/api/v1/notifications")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + wardenToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items[0].title").exists());
    }

    @Test
    void concurrentLateEntryApprovalsRespectMonthlyFiveLimit() throws Exception {
        String snehaToken = tokenFor("22IT042"); // Sneha starts with 0 used
        String facultyToken = tokenFor("FA-0412");
        LocalDate tomorrow = LocalDate.now().plusDays(1);

        // Submit 7 pending requests (Sneha currently has 0 approved, so submission succeeds)
        java.util.List<String> pendingIds = new java.util.ArrayList<>();
        for (int i = 0; i < 7; i++) {
            RequestDtos.CreateLateEntryRequest req = new RequestDtos.CreateLateEntryRequest(
                    tomorrow, LocalTime.of(22, 30), "10:30 PM",
                    "Concurrent test evening lab #" + i, false, null);
            MvcResult res = mockMvc.perform(post("/api/v1/late-entries")
                            .header(HttpHeaders.AUTHORIZATION, "Bearer " + snehaToken)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(req)))
                    .andExpect(status().isCreated())
                    .andReturn();
            pendingIds.add(objectMapper.readTree(res.getResponse().getContentAsString()).get("id").asText());
        }

        // Approve all 7 concurrently from multiple threads -> at most 5 may succeed
        java.util.concurrent.ExecutorService pool = java.util.concurrent.Executors.newFixedThreadPool(4);
        java.util.concurrent.atomic.AtomicInteger approved = new java.util.concurrent.atomic.AtomicInteger();
        java.util.concurrent.CountDownLatch startGate = new java.util.concurrent.CountDownLatch(1);
        java.util.List<java.util.concurrent.Future<?>> futures = new java.util.ArrayList<>();
        for (String id : pendingIds) {
            futures.add(pool.submit(() -> {
                startGate.await();
                int status = mockMvc.perform(patch("/api/v1/late-entries/" + id + "/approve")
                                .header(HttpHeaders.AUTHORIZATION, "Bearer " + facultyToken))
                        .andReturn().getResponse().getStatus();
                if (status == 200) approved.incrementAndGet();
                return null;
            }));
        }
        startGate.countDown();
        for (var f : futures) f.get();
        pool.shutdown();

        assertThat(approved.get()).isEqualTo(5);

        MvcResult quotaRes = mockMvc.perform(get("/api/v1/late-entries/my-quota")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + snehaToken))
                .andExpect(status().isOk())
                .andReturn();
        assertThat(objectMapper.readTree(quotaRes.getResponse().getContentAsString()).get("approvedCount").asInt())
                .isEqualTo(5);
    }
}
