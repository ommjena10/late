package com.campus.hostel;

import com.campus.hostel.domain.enums.AttendanceStatus;
import com.campus.hostel.domain.enums.CrossHostelScope;
import com.campus.hostel.domain.enums.GateAction;
import com.campus.hostel.dto.AttendanceDtos;
import com.campus.hostel.dto.AuthDtos;
import com.campus.hostel.dto.DelegationDtos;
import com.campus.hostel.dto.GateDtos;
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
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class GateAttendanceDelegationAndImportTest {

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
    void opaqueBarcodeGateScanAndDuplicateCooldownAndIdempotency() throws Exception {
        String aaravToken = tokenFor("21CS101");
        String guardToken = tokenFor("GD-03");

        // Student gets opaque HMAC-signed barcode token (no PII in token)
        MvcResult passRes = mockMvc.perform(get("/api/v1/students/me/barcode")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + aaravToken))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode pass = objectMapper.readTree(passRes.getResponse().getContentAsString());
        String qrPayload = pass.get("qrPayload").asText();
        assertThat(qrPayload).startsWith("HMS-");
        assertThat(qrPayload).doesNotContain("21CS101");

        // Aarav is currently inside without an outing pass today -> exit blocked
        GateDtos.GateScanRequest scan1 = new GateDtos.GateScanRequest(
                qrPayload, null, null, GateAction.EXIT, null, "idem-key-1");
        mockMvc.perform(post("/api/v1/gate/scan")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + guardToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(scan1)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.allowed").value(false))
                .andExpect(jsonPath("$.statusColor").value("RED"));

        // Retry with same idempotency key returns identical event without creating duplicate
        mockMvc.perform(post("/api/v1/gate/scan")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + guardToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(scan1)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reason").value("No approved outing pass for today"));

        // Second scan within 2 minutes with new key hits duplicate scan guard
        GateDtos.GateScanRequest scan2 = new GateDtos.GateScanRequest(
                qrPayload, null, null, GateAction.EXIT, null, "idem-key-2");
        mockMvc.perform(post("/api/v1/gate/scan")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + guardToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(scan2)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.reason").value("Duplicate scan ignored"));
    }

    @Test
    void wardenDelegationTransfersAttendanceAuthorityAndCrossHostelAccessWorks() throws Exception {
        String sureshToken = tokenFor("WD-07"); // Sunrise Hostel
        String anitaToken = tokenFor("WD-08");  // Lotus Hostel
        String iqbalToken = tokenFor("WD-09");  // Pine Hostel

        // Suggest covers for Suresh -> Lotus (Block B) comes before Pine (Block C)
        MvcResult suggRes = mockMvc.perform(get("/api/v1/warden/delegations/suggestions")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode suggestions = objectMapper.readTree(suggRes.getResponse().getContentAsString());
        assertThat(suggestions.get(0).get("hostelName").asText()).isEqualTo("Lotus Hostel");
        UUID anitaId = UUID.fromString(suggestions.get(0).get("userId").asText());

        // Suresh marks absent today and delegates to Anita
        LocalDate today = LocalDate.now();
        DelegationDtos.CreateDelegationRequest delReq = new DelegationDtos.CreateDelegationRequest(
                null, anitaId, null, today, today.plusDays(1), "Attending conference", false);
        mockMvc.perform(post("/api/v1/warden/delegations")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(delReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("APPROVED"));

        // Find a Sunrise student ID
        MvcResult stRes = mockMvc.perform(get("/api/v1/students?q=21CS101")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + anitaToken))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode stNode = objectMapper.readTree(stRes.getResponse().getContentAsString()).get("items").get(0);
        UUID aaravStudentId = UUID.fromString(stNode.get("id").asText());
        Long sunriseHostelId = stNode.get("hostelId").asLong();

        AttendanceDtos.SaveAttendanceRequest attReq = new AttendanceDtos.SaveAttendanceRequest(
                sunriseHostelId, "Sunrise Hostel", today,
                List.of(new AttendanceDtos.AttendanceMarkItem(aaravStudentId, "21CS101", AttendanceStatus.PRESENT, null)),
                null);

        // Absent Suresh cannot save attendance while covered
        mockMvc.perform(post("/api/v1/attendance/records")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + sureshToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(attReq)))
                .andExpect(status().isForbidden());

        // Acting cover Anita CAN save Sunrise Hostel's attendance
        mockMvc.perform(post("/api/v1/attendance/records")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + anitaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(attReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.saved").value(1));

        // Iqbal asks Sunrise for ROSTER; acting warden Anita approves it
        DelegationDtos.CreateCrossHostelRequest chReq = new DelegationDtos.CreateCrossHostelRequest(
                sunriseHostelId, "Sunrise Hostel", CrossHostelScope.ROSTER, 2, "Inter-hostel sports list");
        MvcResult chRes = mockMvc.perform(post("/api/v1/cross-hostel/access-requests")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + iqbalToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(chReq)))
                .andExpect(status().isCreated())
                .andReturn();
        String accessId = objectMapper.readTree(chRes.getResponse().getContentAsString()).get("id").asText();

        mockMvc.perform(patch("/api/v1/cross-hostel/access-requests/" + accessId + "/approve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + anitaToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.active").value(true));

        mockMvc.perform(get("/api/v1/cross-hostel/access-requests/" + accessId + "/data")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + iqbalToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.roster").isArray());
    }

    @Test
    void csvBulkStudentImportValidatesAndImportsValidRowsIdempotently() throws Exception {
        String adminToken = tokenFor("SA-001");
        String csv = "Student Name,Registration Number,Email/Phone,Hostel Name,Block,Room Number,Branch/Department,Year/Semester\n" +
                "Naina Gupta,24CS901,naina@college.edu,Sunrise Hostel,Block A,305,CSE,1st / 2\n" +
                "Bad Row,,not-a-contact,Unknown Hostel,Block Z,,CSE,1st / 2\n";

        String payload = objectMapper.writeValueAsString(java.util.Map.of(
                "fileName", "batch.csv",
                "csvContent", csv,
                "idempotencyKey", "batch-test-001"
        ));

        mockMvc.perform(post("/api/v1/imports/students/preview")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(payload))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.validCount").value(1))
                .andExpect(jsonPath("$.invalidCount").value(1));

        mockMvc.perform(post("/api/v1/imports/students")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(payload))
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.successCount").value(1))
                .andExpect(jsonPath("$.failureCount").value(1));

        // Re-submitting same idempotencyKey returns existing job without creating duplicate student
        mockMvc.perform(post("/api/v1/imports/students")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(payload))
                .andExpect(status().isAccepted())
                .andExpect(jsonPath("$.successCount").value(1));
    }

    @Test
    void roomAllocationPreventsExceedingCapacity() throws Exception {
        String adminToken = tokenFor("SA-001");
        MvcResult hostelsRes = mockMvc.perform(get("/api/v1/hostels")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn();
        Long sunriseId = objectMapper.readTree(hostelsRes.getResponse().getContentAsString()).get(0).get("id").asLong();

        // Create a single-bed room 999
        String createRoomJson = "{\"floorNumber\":1,\"roomNumber\":\"999\",\"capacity\":1,\"roomType\":\"SINGLE\"}";
        MvcResult roomRes = mockMvc.perform(post("/api/v1/hostels/" + sunriseId + "/rooms")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(createRoomJson))
                .andExpect(status().isCreated())
                .andReturn();
        Long bedId = objectMapper.readTree(roomRes.getResponse().getContentAsString()).get("beds").get(0).get("id").asLong();

        // Get two students
        MvcResult stRes = mockMvc.perform(get("/api/v1/students?hostelId=" + sunriseId + "&size=2")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode items = objectMapper.readTree(stRes.getResponse().getContentAsString()).get("items");
        String student1 = items.get(0).get("id").asText();
        String student2 = items.get(1).get("id").asText();

        // First allocation succeeds
        mockMvc.perform(post("/api/v1/hostels/allocations")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"studentId\":\"" + student1 + "\",\"bedId\":" + bedId + "}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.roomNumber").value("999"));

        // Second allocation to same full room/bed is blocked with 409 Conflict
        mockMvc.perform(post("/api/v1/hostels/allocations")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"studentId\":\"" + student2 + "\",\"bedId\":" + bedId + "}"))
                .andExpect(status().isConflict());
    }
}
