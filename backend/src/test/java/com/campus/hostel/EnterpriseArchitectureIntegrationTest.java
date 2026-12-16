package com.campus.hostel;

import com.campus.hostel.domain.enums.AttendanceStatus;
import com.campus.hostel.domain.enums.CrossHostelScope;
import com.campus.hostel.dto.AttendanceDtos;
import com.campus.hostel.dto.AuthDtos;
import com.campus.hostel.dto.DelegationDtos;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.time.LocalDate;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@DirtiesContext(classMode = DirtiesContext.ClassMode.AFTER_CLASS)
class EnterpriseArchitectureIntegrationTest {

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

    private Long hostelIdNamed(String token, String name) throws Exception {
        MvcResult res = mockMvc.perform(get("/api/v1/hostels")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
                .andExpect(status().isOk())
                .andReturn();
        for (JsonNode h : objectMapper.readTree(res.getResponse().getContentAsString())) {
            if (name.equals(h.get("name").asText())) {
                return h.get("id").asLong();
            }
        }
        throw new IllegalStateException("Hostel not found: " + name);
    }

    @Test
    void multiTenantHostelStudentsEndpointChecksWardenAndCrossHostelAccess() throws Exception {
        String sureshToken = tokenFor("WD-07"); // Sunrise
        String iqbalToken = tokenFor("WD-09");  // Pine
        Long sunriseId = hostelIdNamed(sureshToken, "Sunrise Hostel");

        // Unassigned warden immediately receives 403 Forbidden via @PreAuthorize
        mockMvc.perform(get("/api/v1/hostels/" + sunriseId + "/students")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + iqbalToken))
                .andExpect(status().isForbidden());

        // Grant temporary ROSTER cross-hostel access for Iqbal
        DelegationDtos.CreateCrossHostelRequest chReq = new DelegationDtos.CreateCrossHostelRequest(
                sunriseId, "Sunrise Hostel", CrossHostelScope.ROSTER, 1, "Joint inspection");
        MvcResult chRes = mockMvc.perform(post("/api/v1/cross-hostel/access-requests")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + iqbalToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(chReq)))
                .andExpect(status().isCreated())
                .andReturn();
        String accessId = objectMapper.readTree(chRes.getResponse().getContentAsString()).get("id").asText();

        mockMvc.perform(patch("/api/v1/cross-hostel/access-requests/" + accessId + "/approve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken))
                .andExpect(status().isOk());

        // Now GET /api/v1/hostels/{id}/students succeeds
        mockMvc.perform(get("/api/v1/hostels/" + sunriseId + "/students")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + iqbalToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items").isArray());
    }

    @Test
    void gateScanSupportsTokenAliasHostelValidationAndRapidBurstDebounce() throws Exception {
        String priyaToken = tokenFor("21EC204");
        String guardToken = tokenFor("GD-03");
        Long sunriseId = hostelIdNamed(guardToken, "Sunrise Hostel");
        Long lotusId = hostelIdNamed(guardToken, "Lotus Hostel");

        MvcResult passRes = mockMvc.perform(get("/api/v1/students/me/barcode")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + priyaToken))
                .andExpect(status().isOk())
                .andReturn();
        String qrPayload = objectMapper.readTree(passRes.getResponse().getContentAsString()).get("qrPayload").asText();

        // Mismatched gateHostelId fails with 403 Forbidden
        String wrongGateJson = objectMapper.writeValueAsString(Map.of(
                "token", qrPayload,
                "gateHostelId", lotusId,
                "action", "EXIT",
                "idempotencyKey", "burst-wrong-" + UUID.randomUUID()
        ));
        mockMvc.perform(post("/api/v1/gate/scan")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + guardToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(wrongGateJson))
                .andExpect(status().isForbidden());

        // Correct hostel + "token" JSON alias works cleanly
        String scan1 = objectMapper.writeValueAsString(Map.of(
                "token", qrPayload,
                "gateHostelId", sunriseId,
                "action", "EXIT",
                "idempotencyKey", "burst-1-" + UUID.randomUUID()
        ));
        mockMvc.perform(post("/api/v1/gate/scan")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + guardToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(scan1))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.studentCode").value("21EC204"));

        // Rapid scan within 5 seconds triggers duplicate debounce even with new idempotency key
        String scan2 = objectMapper.writeValueAsString(Map.of(
                "token", qrPayload,
                "gateHostelId", sunriseId,
                "action", "EXIT",
                "idempotencyKey", "burst-2-" + UUID.randomUUID()
        ));
        mockMvc.perform(post("/api/v1/gate/scan")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + guardToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(scan2))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.allowed").value(false))
                .andExpect(jsonPath("$.reason").value("Duplicate scan ignored"));
    }

    @Test
    void temporaryWardenDelegationLogsDualAttributionInAuditLogs() throws Exception {
        String sureshToken = tokenFor("WD-07"); // Sunrise
        String anitaToken = tokenFor("WD-08");  // Lotus
        String adminToken = tokenFor("SA-001");
        Long sunriseId = hostelIdNamed(sureshToken, "Sunrise Hostel");

        MvcResult suggRes = mockMvc.perform(get("/api/v1/warden/delegations/suggestions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken))
                .andExpect(status().isOk())
                .andReturn();
        UUID anitaId = UUID.fromString(objectMapper.readTree(suggRes.getResponse().getContentAsString()).get(0).get("userId").asText());

        LocalDate today = LocalDate.now();
        DelegationDtos.CreateDelegationRequest delReq = new DelegationDtos.CreateDelegationRequest(
                null, anitaId, sunriseId, today, today.plusDays(1), "Conference travel", false);
        mockMvc.perform(post("/api/v1/warden/delegations")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(delReq)))
                .andExpect(status().isCreated());

        // Anita marks attendance for a Sunrise student while covering
        MvcResult stRes = mockMvc.perform(get("/api/v1/hostels/" + sunriseId + "/students?q=21CS101")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + anitaToken))
                .andExpect(status().isOk())
                .andReturn();
        UUID aaravId = UUID.fromString(objectMapper.readTree(stRes.getResponse().getContentAsString()).get("items").get(0).get("id").asText());

        AttendanceDtos.SaveAttendanceRequest attReq = new AttendanceDtos.SaveAttendanceRequest(
                sunriseId, "Sunrise Hostel", today,
                List.of(new AttendanceDtos.AttendanceMarkItem(aaravId, "21CS101", AttendanceStatus.PRESENT, null)),
                null);
        mockMvc.perform(post("/api/v1/attendance/records")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + anitaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(attReq)))
                .andExpect(status().isOk());

        // Verify audit_logs records both actor (Anita) and on_behalf_of (Suresh)
        MvcResult logsRes = mockMvc.perform(get("/api/v1/admin/audit-logs/cursor?q=attendance&size=10")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode logItems = objectMapper.readTree(logsRes.getResponse().getContentAsString()).get("items");
        boolean foundDualAttribution = false;
        for (JsonNode entry : logItems) {
            if ("Mrs. Anita Desai".equals(entry.path("actorName").asText())
                    && "Mr. Suresh Kumar".equals(entry.path("onBehalfOfName").asText())) {
                foundDualAttribution = true;
                break;
            }
        }
        assertThat(foundDualAttribution).isTrue();
    }

    @Test
    void asyncStreamingBulkCsvImportValidatesRoomCapacityAndExportsErrorsCsv() throws Exception {
        String adminToken = tokenFor("SA-001");
        Long sunriseId = hostelIdNamed(adminToken, "Sunrise Hostel");

        // Create single-capacity room 777
        mockMvc.perform(post("/api/v1/hostels/" + sunriseId + "/rooms")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"floorNumber\":7,\"roomNumber\":\"777\",\"capacity\":1,\"roomType\":\"SINGLE\"}"))
                .andExpect(status().isCreated());

        // CSV tries to place 2 students into single-bed Room 777
        String csv = "Student Name,Registration Number,Email/Phone,Hostel Name,Block,Room Number,Branch/Department,Year/Semester\n" +
                "First Resident,25CS701,first701@college.edu,Sunrise Hostel,Block A,777,CSE,1st / 2\n" +
                "Second OverCap,25CS702,second702@college.edu,Sunrise Hostel,Block A,777,CSE,1st / 2\n";

        String payload = objectMapper.writeValueAsString(Map.of(
                "fileName", "cap_test.csv",
                "csvContent", csv,
                "idempotencyKey", "async-cap-" + UUID.randomUUID()
        ));

        MvcResult createRes = mockMvc.perform(post("/api/v1/imports/students?async=true")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(payload))
                .andExpect(status().isAccepted())
                .andReturn();
        String jobId = objectMapper.readTree(createRes.getResponse().getContentAsString()).get("id").asText();

        JsonNode jobNode = null;
        for (int i = 0; i < 40; i++) {
            MvcResult poll = mockMvc.perform(get("/api/v1/imports/" + jobId)
                            .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                    .andExpect(status().isOk())
                    .andReturn();
            jobNode = objectMapper.readTree(poll.getResponse().getContentAsString());
            String st = jobNode.get("status").asText();
            if (!"PENDING".equals(st) && !"PROCESSING".equals(st)) {
                break;
            }
            Thread.sleep(50);
        }
        assertThat(jobNode).isNotNull();
        assertThat(jobNode.get("status").asText()).isEqualTo("COMPLETED_WITH_ERRORS");
        assertThat(jobNode.get("successCount").asInt()).isEqualTo(1);
        assertThat(jobNode.get("failureCount").asInt()).isEqualTo(1);

        MvcResult errCsv = mockMvc.perform(get("/api/v1/imports/" + jobId + "/errors/csv")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn();
        assertThat(errCsv.getResponse().getContentAsString()).contains("full capacity");
    }

    @Test
    void keysetCursorPaginationTraversesGateAuditNotificationsAndStudents() throws Exception {
        String adminToken = tokenFor("SA-001");

        // Ensure >= 3 notifications visible to Super Admin
        for (int i = 1; i <= 2; i++) {
            mockMvc.perform(post("/api/v1/notifications/emergency-alert")
                            .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"title\":\"Notice " + i + "\",\"message\":\"Cursor test broadcast " + i + "\"}"))
                    .andExpect(status().isOk());
        }

        for (String endpoint : new String[]{
                "/api/v1/gate/recent-events/cursor?size=2",
                "/api/v1/admin/audit-logs/cursor?size=2",
                "/api/v1/notifications/cursor?size=2",
                "/api/v1/students/cursor?size=2"
        }) {
            MvcResult page1Res = mockMvc.perform(get(endpoint)
                            .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                    .andExpect(status().isOk())
                    .andReturn();
            JsonNode page1 = objectMapper.readTree(page1Res.getResponse().getContentAsString());
            assertThat(page1.get("items").size()).isEqualTo(2);
            assertThat(page1.get("hasNext").asBoolean()).isTrue();
            String nextCursor = page1.get("nextCursor").asText();
            assertThat(nextCursor).isNotBlank();

            MvcResult page2Res = mockMvc.perform(get(endpoint + "&cursor=" + nextCursor)
                            .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                    .andExpect(status().isOk())
                    .andReturn();
            JsonNode page2 = objectMapper.readTree(page2Res.getResponse().getContentAsString());
            assertThat(page2.get("items").size()).isGreaterThanOrEqualTo(1);

            Set<String> ids1 = new HashSet<>();
            for (JsonNode n : page1.get("items")) ids1.add(n.get("id").asText());
            for (JsonNode n : page2.get("items")) {
                assertThat(ids1).doesNotContain(n.get("id").asText());
            }
        }
    }
}
