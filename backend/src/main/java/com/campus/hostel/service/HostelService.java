package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.*;
import com.campus.hostel.dto.HostelDtos;
import com.campus.hostel.repository.*;
import com.campus.hostel.security.AccessControlService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class HostelService {

    private final HostelRepository hostelRepository;
    private final BuildingRepository buildingRepository;
    private final FloorRepository floorRepository;
    private final RoomRepository roomRepository;
    private final BedRepository bedRepository;
    private final StudentRepository studentRepository;
    private final StudentAllocationRepository allocationRepository;
    private final WardenAssignmentRepository wardenAssignmentRepository;
    private final StudentCoordinatorRepository coordinatorRepository;
    private final PermissionRequestRepository permissionRepository;
    private final LateEntryRequestRepository lateEntryRepository;
    private final GateEventRepository gateEventRepository;
    private final CrossHostelAccessRepository crossHostelRepository;
    private final AccessControlService accessControlService;
    private final AuditService auditService;

    @Transactional(readOnly = true)
    public List<HostelDtos.HostelDto> listAllHostels() {
        return hostelRepository.findAllByActiveTrueOrderByNameAsc().stream()
                .map(this::toDto)
                .toList();
    }

    @Transactional
    public HostelDtos.HostelDto createHostel(User actor, HostelDtos.CreateHostelRequest req) {
        accessControlService.requirePermission(actor, AppPermissionType.MANAGE_HOSTELS);
        String name = req.name().trim();
        if (hostelRepository.existsByNameIgnoreCase(name)) {
            throw ApiException.conflict("Hostel with this name already exists");
        }

        String code = (req.hostelCode() != null && !req.hostelCode().isBlank())
                ? req.hostelCode().trim().toUpperCase()
                : name.toUpperCase().replaceAll("[^A-Z0-9]+", "-");
        int floorsCount = req.floorsCount() != null && req.floorsCount() > 0 ? req.floorsCount() : 1;
        int bedsPerRoom = req.bedsPerRoom() != null && req.bedsPerRoom() > 0 ? req.bedsPerRoom() : 2;

        Hostel hostel = hostelRepository.save(Hostel.builder()
                .hostelCode(code)
                .name(name)
                .blockLabel(req.blockLabel().trim())
                .hostelType(req.hostelType() != null ? req.hostelType() : HostelType.BOYS)
                .description(req.description() != null && !req.description().isBlank()
                        ? req.description().trim()
                        : "Newly added hostel. Its description can be edited in hostel settings.")
                .rating(new BigDecimal("4.50"))
                .floorsCount(floorsCount)
                .bedsPerRoom(bedsPerRoom)
                .amenities("Free Wi-Fi,Study Hall,Laundry,Gym Access")
                .build());

        provisionDefaultHierarchy(hostel, floorsCount, bedsPerRoom);

        auditService.log(actor, "Added hostel " + name, "Hostel", hostel.getId().toString(), null, null, name, hostel.getId());
        return toDto(hostel);
    }

    @Transactional(readOnly = true)
    public HostelDtos.HostelDashboardDto getDashboard(User actor, Long hostelId) {
        if (!accessControlService.canAccessHostelScope(actor, hostelId, CrossHostelScope.DASHBOARD_SUMMARY)) {
            throw ApiException.forbidden("You do not have access to this hostel's dashboard");
        }
        Hostel hostel = hostelRepository.findById(hostelId)
                .orElseThrow(() -> ApiException.notFound("Hostel not found"));

        long total = studentRepository.countByHostelIdAndActiveTrueAndSoftDeletedAtIsNull(hostelId);
        long outside = studentRepository.countByHostelIdAndActiveTrueAndSoftDeletedAtIsNullAndMovementStatus(
                hostelId, MovementStatus.OUTSIDE_HOSTEL);
        long onLeave = studentRepository.countByHostelIdAndActiveTrueAndSoftDeletedAtIsNullAndMovementStatus(
                hostelId, MovementStatus.ON_APPROVED_LEAVE);
        long inside = Math.max(0, total - outside - onLeave);
        long expectedLateToday = lateEntryRepository.findTodayApproved(false, List.of(hostelId), LocalDate.now()).size();
        long pending = permissionRepository.countByHostelIdAndStatus(hostelId, RequestStatus.PENDING)
                + lateEntryRepository.countByHostelIdAndStatus(hostelId, RequestStatus.PENDING);

        var recentEvents = gateEventRepository
                .searchEvents(false, List.of(hostelId), null, null, null, "", PageRequest.of(0, 15))
                .getContent()
                .stream()
                .map(GateService::toEventDto)
                .toList();

        var pendingPerms = permissionRepository.findByHostelAndStatus(hostelId, RequestStatus.PENDING)
                .stream().map(p -> PermissionService.toUnifiedDto(p)).toList();
        var pendingLate = lateEntryRepository.findByHostelAndOptionalStatus(hostelId, RequestStatus.PENDING)
                .stream().map(l -> LateEntryService.toUnifiedDto(l, 0, 5, false)).toList();

        List<com.campus.hostel.dto.RequestDtos.UnifiedRequestDto> combinedPending = new ArrayList<>();
        combinedPending.addAll(pendingPerms);
        combinedPending.addAll(pendingLate);
        combinedPending.sort((a, b) -> b.createdAt().compareTo(a.createdAt()));

        var incomingData = crossHostelRepository
                .findForUserAndManagedHostels(actor.getId(), List.of(hostelId))
                .stream()
                .filter(c -> c.getTargetHostel().getId().equals(hostelId) && c.getStatus() == CrossHostelStatus.PENDING)
                .map(DelegationService::toCrossHostelDto)
                .toList();

        return new HostelDtos.HostelDashboardDto(
                toDto(hostel),
                total,
                inside,
                outside,
                onLeave,
                expectedLateToday,
                pending,
                recentEvents,
                combinedPending,
                incomingData
        );
    }

    @Transactional(readOnly = true)
    public List<HostelDtos.RoomDto> listRooms(User actor, Long hostelId) {
        if (!accessControlService.canAccessHostelScope(actor, hostelId, CrossHostelScope.ROSTER)) {
            throw ApiException.forbidden("Cannot view rooms for another hostel");
        }
        return roomRepository.findByHostelIdAndActiveTrueOrderByRoomNumberAsc(hostelId).stream()
                .map(room -> {
                    List<Bed> beds = bedRepository.findByRoomIdOrderByBedLabelAsc(room.getId());
                    long occupied = beds.stream().filter(Bed::isOccupied).count();
                    return new HostelDtos.RoomDto(
                            room.getId(),
                            hostelId,
                            room.getRoomNumber(),
                            room.getCapacity(),
                            occupied,
                            Math.max(0, room.getCapacity() - occupied),
                            room.getRoomType(),
                            room.getFloor().getFloorNumber(),
                            beds.stream().map(b -> new HostelDtos.BedDto(b.getId(), b.getBedLabel(), b.isOccupied())).toList()
                    );
                }).toList();
    }

    @Transactional
    public HostelDtos.RoomDto createRoom(User actor, Long hostelId, HostelDtos.CreateRoomRequest req) {
        if (!accessControlService.hasPermission(actor, AppPermissionType.MANAGE_HOSTELS)
                && !accessControlService.canManageHostel(actor, hostelId, LocalDate.now())) {
            throw ApiException.forbidden("Cannot add rooms to this hostel");
        }
        Hostel hostel = hostelRepository.findById(hostelId)
                .orElseThrow(() -> ApiException.notFound("Hostel not found"));
        Building building = buildingRepository.findByHostelIdOrderByCodeAsc(hostelId).stream().findFirst()
                .orElseGet(() -> buildingRepository.save(Building.builder()
                        .hostel(hostel)
                        .code("MAIN")
                        .name(hostel.getBlockLabel())
                        .build()));
        Floor floor = floorRepository.findByBuildingIdAndFloorNumber(building.getId(), req.floorNumber())
                .orElseGet(() -> floorRepository.save(Floor.builder()
                        .building(building)
                        .floorNumber(req.floorNumber())
                        .label("Floor " + req.floorNumber())
                        .build()));

        if (roomRepository.findByHostelIdAndRoomNumber(hostelId, req.roomNumber().trim()).isPresent()) {
            throw ApiException.conflict("Room already exists in this hostel");
        }

        Room room = roomRepository.save(Room.builder()
                .hostel(hostel)
                .floor(floor)
                .roomNumber(req.roomNumber().trim())
                .capacity(req.capacity())
                .roomType(req.roomType() != null ? req.roomType().trim().toUpperCase() : "DOUBLE")
                .build());

        List<HostelDtos.BedDto> bedDtos = new ArrayList<>();
        for (int i = 1; i <= req.capacity(); i++) {
            Bed bed = bedRepository.save(Bed.builder()
                    .room(room)
                    .bedLabel("B" + i)
                    .occupied(false)
                    .build());
            bedDtos.add(new HostelDtos.BedDto(bed.getId(), bed.getBedLabel(), false));
        }

        auditService.log(actor, "Created room " + room.getRoomNumber(), "Room", room.getId().toString(), null, null, "capacity=" + req.capacity(), hostelId);
        return new HostelDtos.RoomDto(room.getId(), hostelId, room.getRoomNumber(), room.getCapacity(), 0, req.capacity(), room.getRoomType(), floor.getFloorNumber(), bedDtos);
    }

    @Transactional
    public HostelDtos.AllocationHistoryDto allocateBed(User actor, HostelDtos.AllocateBedRequest req) {
        Bed bed = bedRepository.findByIdForUpdate(req.bedId())
                .orElseThrow(() -> ApiException.notFound("Bed not found"));
        Room room = roomRepository.findByIdForUpdate(bed.getRoom().getId())
                .orElseThrow(() -> ApiException.notFound("Room not found"));
        Long hostelId = room.getHostel().getId();

        if (!accessControlService.hasPermission(actor, AppPermissionType.MANAGE_HOSTELS)
                && !accessControlService.canManageHostel(actor, hostelId, LocalDate.now())) {
            throw ApiException.forbidden("Not authorized to allocate beds in this hostel");
        }

        if (bed.isOccupied()) {
            throw ApiException.conflict("Selected bed is already occupied");
        }
        long occupiedInRoom = bedRepository.countByRoomIdAndOccupiedTrue(room.getId());
        if (occupiedInRoom >= room.getCapacity()) {
            throw ApiException.conflict("Room has reached full capacity (" + room.getCapacity() + ")");
        }

        Student student = studentRepository.findByIdForUpdate(req.studentId())
                .orElseThrow(() -> ApiException.notFound("Student not found"));

        // Release current bed allocation if transferring
        allocationRepository.findByStudentIdAndCurrentTrue(student.getId()).ifPresent(current -> {
            current.setCurrent(false);
            current.setActiveStudentId(null);
            current.setActiveBedId(null);
            current.setReleasedAt(Instant.now());
            current.setReleaseReason(req.releaseReason() != null ? req.releaseReason() : "Room transfer");
            allocationRepository.saveAndFlush(current);

            Bed oldBed = bedRepository.findByIdForUpdate(current.getBed().getId()).orElse(null);
            if (oldBed != null) {
                oldBed.setOccupied(false);
                bedRepository.saveAndFlush(oldBed);
            }
        });

        bed.setOccupied(true);
        bedRepository.save(bed);

        StudentAllocation allocation = allocationRepository.save(StudentAllocation.builder()
                .student(student)
                .hostel(room.getHostel())
                .room(room)
                .bed(bed)
                .activeStudentId(student.getId())
                .activeBedId(bed.getId())
                .current(true)
                .allocatedBy(actor)
                .allocatedAt(Instant.now())
                .build());

        student.setHostel(room.getHostel());
        student.setRoom(room);
        student.setRoomNumber(room.getRoomNumber());
        student.setBlockLabel(room.getHostel().getBlockLabel());
        student.setUpdatedAt(Instant.now());
        studentRepository.save(student);

        auditService.log(actor, "Allocated bed " + room.getRoomNumber() + "/" + bed.getBedLabel() + " to " + student.getName(),
                "StudentAllocation", allocation.getId().toString(), req.releaseReason(), null, room.getRoomNumber(), hostelId);

        return new HostelDtos.AllocationHistoryDto(
                allocation.getId(),
                student.getName(),
                student.getRegistrationNumber(),
                room.getHostel().getName(),
                room.getRoomNumber(),
                bed.getBedLabel(),
                true,
                allocation.getAllocatedAt(),
                null,
                null
        );
    }

    @Transactional(readOnly = true)
    public int remainingCapacityForRoom(Hostel hostel, String roomNumber) {
        if (hostel == null || roomNumber == null || roomNumber.isBlank()) {
            return 0;
        }
        String cleanRoom = roomNumber.trim();
        return roomRepository.findByHostelIdAndRoomNumber(hostel.getId(), cleanRoom)
                .map(room -> bedRepository.findByRoomIdAndOccupiedFalseAndActiveTrueOrderByBedLabelAsc(room.getId()).size())
                .orElseGet(() -> Math.max(2, hostel.getBedsPerRoom()));
    }

    @Transactional
    public void allocateRoomNumberIfAvailable(Student student, Hostel hostel, String roomNumber, User actor) {
        allocateRoomInternal(student, hostel, roomNumber, actor, false);
    }

    @Transactional
    public void allocateRoomStrict(Student student, Hostel hostel, String roomNumber, User actor) {
        allocateRoomInternal(student, hostel, roomNumber, actor, true);
    }

    private void allocateRoomInternal(Student student, Hostel hostel, String roomNumber, User actor, boolean strictCapacity) {
        if (roomNumber == null || roomNumber.isBlank() || hostel == null) {
            return;
        }
        String cleanRoom = roomNumber.trim();
        Room room = roomRepository.findByHostelIdAndRoomNumber(hostel.getId(), cleanRoom).orElseGet(() -> {
            Building b = buildingRepository.findByHostelIdOrderByCodeAsc(hostel.getId()).stream().findFirst().orElse(null);
            if (b == null) {
                b = buildingRepository.save(Building.builder().hostel(hostel).code("MAIN").name(hostel.getBlockLabel()).build());
            }
            Floor f = floorRepository.findByBuildingIdAndFloorNumber(b.getId(), 1).orElse(null);
            if (f == null) {
                f = floorRepository.save(Floor.builder().building(b).floorNumber(1).label("Floor 1").build());
            }
            Room created = roomRepository.save(Room.builder()
                    .hostel(hostel)
                    .floor(f)
                    .roomNumber(cleanRoom)
                    .capacity(Math.max(2, hostel.getBedsPerRoom()))
                    .roomType("DOUBLE")
                    .build());
            for (int i = 1; i <= created.getCapacity(); i++) {
                bedRepository.save(Bed.builder().room(created).bedLabel("B" + i).occupied(false).build());
            }
            return created;
        });

        List<Bed> freeBeds = bedRepository.findByRoomIdAndOccupiedFalseAndActiveTrueOrderByBedLabelAsc(room.getId());
        if (freeBeds.isEmpty()) {
            if (strictCapacity) {
                throw ApiException.conflict("Room " + cleanRoom + " in " + hostel.getName() + " is at full capacity");
            }
            return;
        }
        if (allocationRepository.findByStudentIdAndCurrentTrue(student.getId()).isEmpty()) {
            Bed bed = freeBeds.get(0);
            bed.setOccupied(true);
            bedRepository.save(bed);
            allocationRepository.save(StudentAllocation.builder()
                    .student(student)
                    .hostel(hostel)
                    .room(room)
                    .bed(bed)
                    .activeStudentId(student.getId())
                    .activeBedId(bed.getId())
                    .current(true)
                    .allocatedBy(actor)
                    .allocatedAt(Instant.now())
                    .build());
            student.setRoom(room);
        }
    }

    public void provisionDefaultHierarchy(Hostel hostel, int floorsCount, int bedsPerRoom) {
        Building building = buildingRepository.save(Building.builder()
                .hostel(hostel)
                .code("MAIN")
                .name(hostel.getBlockLabel())
                .build());
        for (int f = 1; f <= floorsCount; f++) {
            Floor floor = floorRepository.save(Floor.builder()
                    .building(building)
                    .floorNumber(f)
                    .label("Floor " + f)
                    .build());
            for (int r = 1; r <= 4; r++) {
                String roomNo = String.valueOf(f * 100 + r);
                Room room = roomRepository.save(Room.builder()
                        .hostel(hostel)
                        .floor(floor)
                        .roomNumber(roomNo)
                        .capacity(bedsPerRoom)
                        .roomType(bedsPerRoom <= 1 ? "SINGLE" : (bedsPerRoom == 2 ? "DOUBLE" : "TRIPLE"))
                        .build());
                for (int b = 1; b <= bedsPerRoom; b++) {
                    bedRepository.save(Bed.builder()
                            .room(room)
                            .bedLabel("B" + b)
                            .occupied(false)
                            .build());
                }
            }
        }
    }

    public HostelDtos.HostelDto toDto(Hostel h) {
        String wardenName = wardenAssignmentRepository.findPrimaryActiveByHostelId(h.getId())
                .map(w -> w.getUser().getName())
                .orElse("Unassigned");
        String coordinatorName = coordinatorRepository.findByHostelIdAndActiveTrue(h.getId()).stream()
                .findFirst()
                .map(c -> c.getUser().getName())
                .orElse("Not assigned");

        long totalStudents = studentRepository.countByHostelIdAndActiveTrueAndSoftDeletedAtIsNull(h.getId());
        long outside = studentRepository.countByHostelIdAndActiveTrueAndSoftDeletedAtIsNullAndMovementStatus(
                h.getId(), MovementStatus.OUTSIDE_HOSTEL);
        long inside = Math.max(0, totalStudents - outside);
        long pending = permissionRepository.countByHostelIdAndStatus(h.getId(), RequestStatus.PENDING)
                + lateEntryRepository.countByHostelIdAndStatus(h.getId(), RequestStatus.PENDING);

        List<String> amenities = h.getAmenities() == null || h.getAmenities().isBlank()
                ? List.of()
                : Arrays.stream(h.getAmenities().split(",")).map(String::trim).filter(s -> !s.isEmpty()).toList();

        return new HostelDtos.HostelDto(
                h.getId(),
                h.getHostelCode(),
                h.getName(),
                h.getBlockLabel(),
                h.getHostelType(),
                h.getDescription(),
                h.getRating(),
                h.getFloorsCount(),
                h.getBedsPerRoom(),
                h.getMonthlyFee(),
                h.getCurfewTime(),
                h.getGraceMinutes(),
                h.getTimezone(),
                amenities,
                wardenName,
                coordinatorName,
                totalStudents,
                inside,
                outside,
                pending
        );
    }
}
