const std = @import("std");
const make4x6PortraitCroppedPure = @import("lib.zig").make4x6PortraitCroppedPure;
const make4x6PortraitCropped = @import("lib.zig").make4x6PortraitCropped;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();

    const allocator = gpa.allocator();

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    if (args.len != 3) {
        std.debug.print("Usage: {s} <input_path> <output_path>\n", .{args[0]});
        return error.InvalidArgs;
    }

    const input_path = args[1];
    const output_path = args[2];

    make4x6PortraitCroppedPure(allocator, input_path, output_path) catch |err| switch (err) {
        error.FeatureDisabled => try make4x6PortraitCropped(allocator, input_path, output_path),
        else => return err,
    };
    std.debug.print("Successfully created {s}\n", .{output_path});
}
