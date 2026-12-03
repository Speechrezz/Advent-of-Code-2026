const std = @import("std");

const num_colors = 6;

fn charToColor(char: u8) ?u32 {
    return switch (char) {
        'r' => 0,
        'o' => 1,
        'y' => 2,
        'g' => 3,
        'b' => 4,
        'v' => 5,
        else => null,
    };
}

fn distanceBetweenColors(current: u32, next: u32) u32 {
    return @mod(num_colors + next - current - 1, num_colors) + 1;
}

fn part1(contents: []const u8) u32 {
    var traveled: u32 = 0;
    var current: u32 = 0;

    for (contents) |char| {
        const next = charToColor(char) orelse break;

        traveled += distanceBetweenColors(current, next);
        current = next;
    }

    return traveled;
}

fn pickLongestDistance(current: u32, counts: [num_colors]u32) ?u32 {
    for (0..num_colors) |i| {
        const next = @mod(num_colors + current - i, num_colors);
        if (counts[next] > 0) return @intCast(next);
    }

    return null;
}

fn part2(contents: []const u8) u32 {
    var counts: [num_colors]u32 = @splat(0);

    for (contents) |char| {
        const color = charToColor(char) orelse break;
        counts[color] += 1;
    }

    var traveled: u32 = 0;
    var current: u32 = 0;

    while (true) {
        const next = pickLongestDistance(current, counts) orelse break;
        counts[next] -= 1;

        traveled += distanceBetweenColors(current, next);
        current = next;
    }

    return traveled;
}

pub fn main(init: std.process.Init) !void {
    const arena: std.mem.Allocator = init.arena.allocator();
    const io = init.io;

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        io,
        "day2/input.txt",
        arena,
        .limited(1024 * 1024),
    );

    std.debug.print("Part1: {}\n", .{part1(contents)});
    std.debug.print("Part2: {}\n", .{part2(contents)});
}

test {
    try std.testing.expectEqual(16, part1("obbvb"));
    try std.testing.expectEqual(11, part1("roygbv"));
    try std.testing.expectEqual(30, part1("vbgyor"));
    try std.testing.expectEqual(35, part1("vvvvvv"));

    try std.testing.expectEqual(32, part2("rybryb"));
    try std.testing.expectEqual(33, part2("vrvbvg"));
    try std.testing.expectEqual(55, part2("groovyyoyo"));
    try std.testing.expectEqual(103, part2("roygbvroygbvroygbv"));
}
