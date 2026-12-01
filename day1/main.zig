const std = @import("std");

pub fn desc(counts: []const u32, id_a: u32, id_b: u32) bool {
    return counts[id_a] > counts[id_b];
}

pub fn main(init: std.process.Init) !void {
    const arena: std.mem.Allocator = init.arena.allocator();
    const io = init.io;

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        io,
        "day1/input.txt",
        arena,
        .limited(1024 * 1024),
    );

    // Count number of occurances of each ID

    var counts: [1000]u32 = @splat(0);

    var it = std.mem.tokenizeAny(u8, contents, "\n\r ");
    while (it.next()) |token| {
        const id = try std.fmt.parseUnsigned(u32, token, 10);
        counts[id] += 1;
    }

    // Find top 3 most common IDs

    var sorted_ids: [1000]u32 = undefined;
    for (&sorted_ids, 0..) |*id, i| {
        id.* = @intCast(i);
    }

    std.sort.block(
        u32,
        &sorted_ids,
        @as([]const u32, &counts),
        desc,
    );

    var product: u32 = 1;
    for (0..3) |i| {
        product *= sorted_ids[i];
    }

    std.debug.print("Part1: {}\n", .{product});

    // Find top 3 least common IDs

    var first_non_counted_index: usize = 0;
    for (sorted_ids, 0..) |id, i| {
        if (counts[id] == 0) {
            first_non_counted_index = i;
            break;
        }
    }

    product = 1;
    for (first_non_counted_index - 3..first_non_counted_index) |i| {
        product *= sorted_ids[i];
    }

    std.debug.print("Part2: {}\n", .{product});
}
