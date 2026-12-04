const std = @import("std");

const max_code_len = 16;
const missing_char = '?';
const nil_char = 0;

fn findShortestSequence(allocator: std.mem.Allocator, code: []const u8) !usize {
    const missing_values = try allocator.alloc(u8, code.len);
    defer allocator.free(missing_values);

    for (1..code.len) |i| {
        @memset(missing_values, 0);
        const sub_code = code[0..i];
        const remaining_code = code[i..];

        for (remaining_code, 0..) |remaining, j| {
            const sub_code_idx = @mod(j, i);
            const char = sub_code[sub_code_idx];
            const missing = &missing_values[sub_code_idx];

            if (remaining == missing_char) continue;

            if (char == missing_char) {
                if (missing.* == nil_char) {
                    missing.* = remaining;
                } else if (missing.* != remaining) {
                    break;
                }
            } else if (remaining != char) {
                break;
            }
        } else {
            return i;
        }
    }

    return code.len;
}

fn part1(allocator: std.mem.Allocator, contents: []const u8) !usize {
    var it = std.mem.tokenizeAny(u8, contents, "\n\r ");

    var count: usize = 0;
    while (it.next()) |code| {
        count += try findShortestSequence(allocator, code);
    }

    return count;
}

fn part2(allocator: std.mem.Allocator, contents: []const u8) !usize {
    var code: std.ArrayList(u8) = try .initCapacity(allocator, contents.len);
    defer code.deinit(allocator);

    var it = std.mem.tokenizeAny(u8, contents, "\n\r ");
    while (it.next()) |line| {
        code.appendSliceAssumeCapacity(line);
    }

    return try findShortestSequence(allocator, code.items);
}

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const gpa: std.mem.Allocator = init.gpa;
    const io = init.io;

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        io,
        "day4/input.txt",
        arena,
        .limited(1024 * 1024),
    );

    std.debug.print("Part1: {}\n", .{try part1(gpa, contents)});
    std.debug.print("Part2: {}\n", .{try part2(gpa, contents)});
}

test "Part 1" {
    const allocator = std.testing.allocator;

    try std.testing.expectEqual(3, try findShortestSequence(allocator, "rgbrgbrgbr"));
    try std.testing.expectEqual(2, try findShortestSequence(allocator, "?rv"));
    try std.testing.expectEqual(5, try findShortestSequence(allocator, "o??v???y"));
    try std.testing.expectEqual(4, try findShortestSequence(allocator, "??bg?v??"));
    try std.testing.expectEqual(1, try findShortestSequence(allocator, "??b?????"));
    try std.testing.expectEqual(1, try findShortestSequence(allocator, "???"));
}

test "Part 2" {
    const allocator = std.testing.allocator;

    try std.testing.expectEqual(16, try findShortestSequence(
        allocator,
        "rro???g?g?????r???????g???yy?v?o???vb?g???y??v?or????r?o????????r??v?r",
    ));
}
