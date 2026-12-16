package com.campus.hostel.dto;

import com.campus.hostel.domain.enums.HostelType;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

public final class HostelDtos {
    private HostelDtos() {}

    public record HostelDto(
            Long id,
            String hostelCode,
            String name,
            String blockLabel,
            HostelType hostelType,
            String description,
            BigDecimal rating,
            int floorsCount,
            int bedsPerRoom,
            BigDecimal monthlyFee,
            LocalTime curfewTime,
            int graceMinutes,
            String timezone,
            List<String> amenities,
            String wardenName,
            String coordinatorName,
            long studentCount,
            long insideCount,
            long outsideCount,
            long pendingRequests
    ) {}

    public record CreateHostelRequest(
            @NotBlank(message = "Hostel name is required")
            String name,
            @NotBlank(message = "Block label is required")
            String blockLabel,
            String hostelCode,
            HostelType hostelType,
            String wardenName,
            String description,
            Integer floorsCount,
            Integer bedsPerRoom
    ) {}

    public record BedDto(Long id, String bedLabel, boolean occupied) {}

    public record RoomDto(
            Long id,
            Long hostelId,
            String roomNumber,
            int capacity,
            long occupiedCount,
            long availableBeds,
            String roomType,
            int floorNumber,
            List<BedDto> beds
    ) {}

    public record CreateRoomRequest(
            @Min(1) int floorNumber,
            @NotBlank(message = "Room number is required") String roomNumber,
            @Min(1) int capacity,
            String roomType
    ) {}

    public record AllocateBedRequest(
            @NotNull UUID studentId,
            @NotNull Long bedId,
            String releaseReason
    ) {}

    public record AllocationHistoryDto(
            UUID id,
            String studentName,
            String registrationNumber,
            String hostelName,
            String roomNumber,
            String bedLabel,
            boolean current,
            Instant allocatedAt,
            Instant releasedAt,
            String releaseReason
    ) {}

    public record HostelDashboardDto(
            HostelDto hostel,
            long totalStudents,
            long insideCount,
            long outsideCount,
            long onApprovedLeaveCount,
            long expectedLateReturnsCount,
            long pendingRequestsCount,
            List<GateDtos.GateEventDto> recentGateEvents,
            List<RequestDtos.UnifiedRequestDto> pendingRequests,
            List<DelegationDtos.CrossHostelAccessDto> incomingDataRequests
    ) {}
}
