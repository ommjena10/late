package com.campus.hostel.common;

import java.util.List;

/**
 * Keyset (cursor) paginated slice avoiding SQL OFFSET scans and full COUNT(*) queries at 5.5M+ scale.
 */
public record CursorPageResponse<T>(
        List<T> items,
        String nextCursor,
        boolean hasNext
) {}
