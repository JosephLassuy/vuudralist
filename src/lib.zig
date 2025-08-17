const std = @import("std");
const testing = std.testing;

extern "c" fn system(command: [*:0]const u8) c_int;

// Export functions with C calling convention for Node.js FFI
export fn add(a: f64, b: f64) f64 {
    return a + b;
}

export fn multiply(a: f64, b: f64) f64 {
    return a * b;
}

export fn factorial(n: u32) u64 {
    if (n <= 1) return 1;
    var result: u64 = 1;
    var i: u32 = 2;
    while (i <= n) : (i += 1) {
        result *= i;
    }
    return result;
}

export fn fibonacci(n: u32) u64 {
    if (n <= 1) return n;
    var a: u64 = 0;
    var b: u64 = 1;
    var i: u32 = 2;
    while (i <= n) : (i += 1) {
        const temp = a + b;
        a = b;
        b = temp;
    }
    return b;
}

export fn is_prime(n: u32) bool {
    if (n < 2) return false;
    if (n == 2) return true;
    if (n % 2 == 0) return false;

    var i: u32 = 3;
    while (i * i <= n) : (i += 2) {
        if (n % i == 0) return false;
    }
    return true;
}

export fn power(base: f64, exponent: f64) f64 {
    return std.math.pow(f64, base, exponent);
}

export fn square_root(n: f64) f64 {
    return std.math.sqrt(n);
}

// String length function (works with null-terminated strings)
export fn string_length(str: [*:0]const u8) u32 {
    var len: u32 = 0;
    while (str[len] != 0) : (len += 1) {}
    return len;
}

// Array sum function
export fn array_sum(arr: [*]const f64, len: u32) f64 {
    var sum: f64 = 0;
    var i: u32 = 0;
    while (i < len) : (i += 1) {
        sum += arr[i];
    }
    return sum;
}

// Tests
test "add function" {
    try testing.expect(add(2.5, 3.5) == 6.0);
}

test "multiply function" {
    try testing.expect(multiply(4.0, 5.0) == 20.0);
}

test "factorial function" {
    try testing.expect(factorial(5) == 120);
    try testing.expect(factorial(0) == 1);
}

test "fibonacci function" {
    try testing.expect(fibonacci(0) == 0);
    try testing.expect(fibonacci(1) == 1);
    try testing.expect(fibonacci(10) == 55);
}

test "is_prime function" {
    try testing.expect(is_prime(2) == true);
    try testing.expect(is_prime(17) == true);
    try testing.expect(is_prime(4) == false);
    try testing.expect(is_prime(15) == false);
}

test "power function" {
    try testing.expect(power(2.0, 3.0) == 8.0);
}

test "square_root function" {
    try testing.expect(square_root(9.0) == 3.0);
}

const config = blk: {
    if (@hasDecl(@import("root"), "config")) {
        break :blk @import("config");
    }
    const Fallback = struct {
        pub const with_mupdf = false;
    };
    break :blk Fallback;
};

pub fn make4x6PortraitCroppedPure(allocator: std.mem.Allocator, input_path: []const u8, output_path: []const u8) !void {
    if (!config.with_mupdf) return error.FeatureDisabled;

    // Minimal C bindings for MuPDF we need. Caller must link libmupdf.
    const c = struct {
        pub const int = c_int;
        pub const char = u8;
        pub const float = f32;

        extern fn fz_new_context(alloc: ?*anyopaque, locks: ?*anyopaque, max_store: usize) ?*anyopaque;
        extern fn fz_drop_context(ctx: ?*anyopaque) void;
        extern fn fz_register_document_handlers(ctx: ?*anyopaque) void;

        extern fn fz_open_document(ctx: ?*anyopaque, filename: [*]const char) ?*anyopaque;
        extern fn fz_drop_document(ctx: ?*anyopaque, doc: ?*anyopaque) void;
        extern fn fz_count_pages(ctx: ?*anyopaque, doc: ?*anyopaque) int;

        extern fn fz_load_page(ctx: ?*anyopaque, doc: ?*anyopaque, number: int) ?*anyopaque;
        extern fn fz_drop_page(ctx: ?*anyopaque, page: ?*anyopaque) void;
        extern fn fz_bound_page(ctx: ?*anyopaque, page: ?*anyopaque) fz_rect;

        extern fn fz_new_pixmap_from_page_number(ctx: ?*anyopaque, doc: ?*anyopaque, number: int, ctm: fz_matrix, colorspace: ?*anyopaque, alpha: int) ?*anyopaque;
        extern fn fz_drop_pixmap(ctx: ?*anyopaque, pix: ?*anyopaque) void;
        extern fn fz_pixmap_width(ctx: ?*anyopaque, pix: ?*anyopaque) int;
        extern fn fz_pixmap_height(ctx: ?*anyopaque, pix: ?*anyopaque) int;

        extern fn fz_new_draw_device(ctx: ?*anyopaque, ctm: fz_matrix, pix: ?*anyopaque) ?*anyopaque;
        extern fn fz_run_page(ctx: ?*anyopaque, page: ?*anyopaque, dev: ?*anyopaque, transform: fz_matrix, cookie: ?*anyopaque) void;
        extern fn fz_close_device(ctx: ?*anyopaque, dev: ?*anyopaque) void;
        extern fn fz_drop_device(ctx: ?*anyopaque, dev: ?*anyopaque) void;

        extern fn fz_new_document_writer(ctx: ?*anyopaque, filename: [*]const char, format: [*]const char, options: [*]const char) ?*anyopaque;
        extern fn fz_begin_page(ctx: ?*anyopaque, w: float, h: float) void;
        extern fn fz_end_page(ctx: ?*anyopaque) void;
        extern fn fz_drop_document_writer(ctx: ?*anyopaque, w: ?*anyopaque) void;
        extern fn fz_write_pixmap_as_page(ctx: ?*anyopaque, w: ?*anyopaque, pix: ?*anyopaque) void;

        pub const fz_matrix = extern struct { a: f32, b: f32, c: f32, d: f32, e: f32, f: f32 };
        pub const fz_rect = extern struct { x0: f32, y0: f32, x1: f32, y1: f32 };
    };

    // Target page 4x6 inches in points (1/72 in).
    const target_w_pts: f32 = 288.0;
    const target_h_pts: f32 = 432.0;

    const ctx = c.fz_new_context(null, null, 512 * 1024 * 1024) orelse return error.MuPdfInitFailed;
    defer c.fz_drop_context(ctx);
    c.fz_register_document_handlers(ctx);

    const c_input = try allocator.alloc(u8, input_path.len + 1);
    defer allocator.free(c_input);
    var ci: usize = 0;
    while (ci < input_path.len) : (ci += 1) {
        c_input[ci] = input_path[ci];
    }
    c_input[input_path.len] = 0;

    const c_output = try allocator.alloc(u8, output_path.len + 1);
    defer allocator.free(c_output);
    var co: usize = 0;
    while (co < output_path.len) : (co += 1) {
        c_output[co] = output_path[co];
    }
    c_output[output_path.len] = 0;

    const doc = c.fz_open_document(ctx, c_input.ptr) orelse return error.MuPdfOpenFailed;
    defer c.fz_drop_document(ctx, doc);

    // For single-page labels, just use page 0.
    const page = c.fz_load_page(ctx, doc, 0) orelse return error.MuPdfLoadPageFailed;
    defer c.fz_drop_page(ctx, page);

    const bounds = c.fz_bound_page(ctx, page);
    const src_w = bounds.x1 - bounds.x0;
    const src_h = bounds.y1 - bounds.y0;

    // Compute uniform scale to fit inside 4x6 while preserving aspect ratio.
    const sx = target_w_pts / src_w;
    const sy = target_h_pts / src_h;
    const scale = if (sx < sy) sx else sy;

    const mat = c.fz_matrix{ .a = scale, .b = 0, .c = 0, .d = scale, .e = 0, .f = 0 };

    // Render page to pixmap at computed scale.
    const pix = c.fz_new_pixmap_from_page_number(ctx, doc, 0, mat, null, 0) orelse return error.MuPdfRasterizeFailed;
    defer c.fz_drop_pixmap(ctx, pix);

    // Write a one-page PDF sized exactly 4x6 and place the pixmap as the page.
    const writer = c.fz_new_document_writer(ctx, c_output.ptr, "pdf", "compress=true") orelse return error.MuPdfWriterFailed;
    defer c.fz_drop_document_writer(ctx, writer);

    // If rendered size is smaller than target, MuPDF will place at origin; we rely on fit.
    c.fz_begin_page(ctx, target_w_pts, target_h_pts);
    c.fz_write_pixmap_as_page(ctx, writer, pix);
    c.fz_end_page(ctx);
}

pub fn make4x6PortraitCropped(allocator: std.mem.Allocator, input_path: []const u8, output_path: []const u8) !void {
    // Prepare a temporary cropped file path and attempt to run pdfcrop.
    var cropped_path: ?[]u8 = null;

    defer {
        if (cropped_path) |p| {
            // Best-effort cleanup of temp file and memory.
            std.fs.cwd().deleteFile(p) catch {};
            allocator.free(p);
        }
    }

    // Create a temp cropped path and try to crop; on failure, fall back to input_path.
    cropped_path = try std.fmt.allocPrint(allocator, "{s}.tmp-cropped.pdf", .{output_path});
    var argv_crop = [_][]const u8{
        "pdfcrop",
        "--margins",
        "0",
        input_path,
        cropped_path.?,
    };
    runCommand(allocator, &argv_crop) catch {
        // If pdfcrop is unavailable or fails, delete any partial file and discard the temp path.
        std.fs.cwd().deleteFile(cropped_path.?) catch {};
        allocator.free(cropped_path.?);
        cropped_path = null;
    };

    const to_fit_path: []const u8 = if (cropped_path) |p| p else input_path;

    // Ghostscript command to force exact 4x6 inch page (288x432 points), fit content, disable auto-rotation.
    var argv_gs = [_][]const u8{
        "gs",
        "-o",
        output_path,
        "-sDEVICE=pdfwrite",
        "-dFIXEDMEDIA",
        "-dPDFFitPage",
        "-dAutoRotatePages=/None",
        "-dCompatibilityLevel=1.4",
        "-dDEVICEWIDTHPOINTS=288",
        "-dDEVICEHEIGHTPOINTS=432",
        to_fit_path,
    };
    try runCommand(allocator, &argv_gs);
}

fn runCommand(allocator: std.mem.Allocator, argv: []const []const u8) !void {
    // Build a shell-quoted command string and invoke via system().
    var cmd_buf = std.ArrayList(u8).init(allocator);
    defer cmd_buf.deinit();

    for (argv, 0..) |arg, idx| {
        if (idx != 0) try cmd_buf.append(' ');
        // Single-quote each arg
        try cmd_buf.append('\'');
        var i: usize = 0;
        while (i < arg.len) : (i += 1) {
            const ch = arg[i];
            if (ch == '\'') {
                try cmd_buf.appendSlice("'\\''");
            } else {
                try cmd_buf.append(ch);
            }
        }
        try cmd_buf.append('\'');
    }

    const cmd_slice = try cmd_buf.toOwnedSlice();
    defer allocator.free(cmd_slice);

    var cmd_cstr = try allocator.allocSentinel(u8, cmd_slice.len, 0);
    defer allocator.free(cmd_cstr);
    var ci: usize = 0;
    while (ci < cmd_slice.len) : (ci += 1) {
        cmd_cstr[ci] = cmd_slice[ci];
    }
    // Null terminator already provided by allocSentinel

    const rc: c_int = system(cmd_cstr.ptr);
    if (rc != 0) return error.ProcessFailed;
}

export fn make_4x6_label(input_cstr: [*:0]const u8, output_cstr: [*:0]const u8) c_int {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const input_path = std.mem.span(input_cstr);
    const output_path = std.mem.span(output_cstr);

    make4x6PortraitCropped(allocator, input_path, output_path) catch return -1;
    return 0;
}

export fn make_4x6_label_pure(input_cstr: [*:0]const u8, output_cstr: [*:0]const u8) c_int {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const input_path = std.mem.span(input_cstr);
    const output_path = std.mem.span(output_cstr);

    make4x6PortraitCroppedPure(allocator, input_path, output_path) catch return -1;
    return 0;
}
