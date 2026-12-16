package com.campus.hostel.controller;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.dto.ImportDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.ImportService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/imports")
@RequiredArgsConstructor
public class ImportController {

    private final ImportService importService;
    private final AccessControlService accessControlService;

    public record CsvTextRequest(String fileName, String csvContent, String idempotencyKey) {}

    @GetMapping("/template")
    public ResponseEntity<String> template() {
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=student_import_template.csv")
                .contentType(MediaType.parseMediaType("text/csv"))
                .body(ImportService.CSV_TEMPLATE);
    }

    @PostMapping(value = "/students/preview", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ImportDtos.ImportPreviewResponse> previewFile(@RequestParam("file") MultipartFile file) {
        User actor = accessControlService.requireCurrentUserEntity();
        try {
            return ResponseEntity.ok(importService.previewStudentsCsv(actor, file.getInputStream()));
        } catch (IOException ex) {
            throw ApiException.badRequest("Could not read uploaded file");
        }
    }

    @PostMapping(value = "/students/preview", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<ImportDtos.ImportPreviewResponse> previewText(@RequestBody CsvTextRequest req) {
        User actor = accessControlService.requireCurrentUserEntity();
        byte[] bytes = (req.csvContent() != null ? req.csvContent() : "").getBytes(StandardCharsets.UTF_8);
        return ResponseEntity.ok(importService.previewStudentsCsv(actor, new ByteArrayInputStream(bytes)));
    }

    @PostMapping(value = "/students", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ImportDtos.ImportJobDto> importFile(
            @RequestParam("file") MultipartFile file,
            @RequestParam(required = false) String idempotencyKey,
            @RequestParam(defaultValue = "false") boolean async) {
        User actor = accessControlService.requireCurrentUserEntity();
        try {
            return ResponseEntity.status(HttpStatus.ACCEPTED).body(
                    importService.createImportJob(actor, file.getOriginalFilename(), idempotencyKey, file.getInputStream(), async));
        } catch (IOException ex) {
            throw ApiException.badRequest("Could not read uploaded file");
        }
    }

    @PostMapping(value = "/students", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<ImportDtos.ImportJobDto> importText(
            @RequestBody CsvTextRequest req,
            @RequestParam(defaultValue = "false") boolean async) {
        User actor = accessControlService.requireCurrentUserEntity();
        byte[] bytes = (req.csvContent() != null ? req.csvContent() : "").getBytes(StandardCharsets.UTF_8);
        return ResponseEntity.status(HttpStatus.ACCEPTED).body(
                importService.createImportJob(actor, req.fileName(), req.idempotencyKey(), new ByteArrayInputStream(bytes), async));
    }

    @GetMapping
    public ResponseEntity<PagedResponse<ImportDtos.ImportJobDto>> listJobs(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(importService.listJobs(actor, PageRequest.of(page, Math.min(size, 100))));
    }

    @GetMapping("/{jobId}")
    public ResponseEntity<ImportDtos.ImportJobDto> getJob(@PathVariable UUID jobId) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(importService.getJob(actor, jobId));
    }

    @GetMapping("/{jobId}/errors")
    public ResponseEntity<?> errors(@PathVariable UUID jobId) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(importService.getJob(actor, jobId).issues());
    }

    @GetMapping("/{jobId}/errors/csv")
    public ResponseEntity<String> downloadErrorsCsv(@PathVariable UUID jobId) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=import_errors_" + jobId + ".csv")
                .contentType(MediaType.parseMediaType("text/csv"))
                .body(importService.exportFailedRowsCsv(actor, jobId));
    }

    @PostMapping("/{jobId}/retry")
    public ResponseEntity<ImportDtos.ImportJobDto> retry(@PathVariable UUID jobId) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(importService.retryJob(actor, jobId));
    }
}
