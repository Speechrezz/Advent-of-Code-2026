const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const arena: std.mem.Allocator = init.arena.allocator();
    const io = init.io;

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        io,
        "input.txt",
        arena,
        .limited(1024 * 1024),
    );

    std.debug.print("contents: {s}\n", .{contents});
}
