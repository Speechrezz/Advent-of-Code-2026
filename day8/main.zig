const std = @import("std");

const Parameters = struct {
    seed: []const u8,
    start: usize,
    length: usize,

    pub fn parse(contents: []const u8) !@This() {
        var line_it = std.mem.tokenizeAny(u8, contents, "\n\r");

        var line = line_it.next().?;
        var pos = std.mem.find(u8, line, ": ").?;
        const seed = line[pos + 2 ..];

        line = line_it.next().?;
        pos = std.mem.find(u8, line, ": ").?;
        const start = try std.fmt.parseUnsigned(usize, line[pos + 2 ..], 10);

        line = line_it.next().?;
        pos = std.mem.find(u8, line, ": ").?;
        const length = try std.fmt.parseUnsigned(usize, line[pos + 2 ..], 10);

        return .{
            .seed = seed,
            .start = start,
            .length = length,
        };
    }
};

fn generatePassword(gpa: std.mem.Allocator, contents: []const u8) ![]const u8 {
    const params: Parameters = try .parse(contents);
    const min_seq_length = params.start + params.length;

    var seq: std.ArrayList(u8) = .empty;
    defer seq.deinit(gpa);

    try seq.appendSlice(gpa, params.seed);

    var i: usize = 0;
    while (seq.items.len < min_seq_length) : (i += 1) {
        const sub_seq = seq.items[i .. 2 * i + 1];

        for (0..sub_seq.len) |j| {
            try seq.append(gpa, sub_seq[sub_seq.len - j - 1]);
        }
    }

    const password = seq.items[params.start - 1 .. params.start + params.length - 1];
    return gpa.dupe(u8, password);
}

fn part1(gpa: std.mem.Allocator, contents: []const u8) ![]const u8 {
    return try generatePassword(gpa, contents);
}

fn calcPatternIndex(seq_idx: usize) usize {
    const idx_float: f64 = @floatFromInt(seq_idx);
    const inner = @sqrt(1.0 + 8.0 * idx_float);
    return @intFromFloat(@divTrunc(inner - 1.0, 2.0));
}

fn calcStartSeqIndex(pattern_idx: usize) usize {
    return (pattern_idx * (pattern_idx + 1)) >> 1;
}

fn calcPatternOffset(seq_idx: usize, pattern_idx: usize) usize {
    return pattern_idx + calcStartSeqIndex(pattern_idx) - seq_idx;
}

fn charAtIndex(seed: []const u8, idx: usize) u8 {
    if (idx < seed.len) {
        return seed[idx];
    }

    const seq_idx = idx - seed.len;
    const pattern_idx = calcPatternIndex(seq_idx);
    const pattern_offset = calcPatternOffset(seq_idx, pattern_idx);
    const read_idx = pattern_idx + pattern_offset;

    return charAtIndex(seed, read_idx);
}

fn generatePasswordFast(gpa: std.mem.Allocator, contents: []const u8, start_offset: usize) ![]const u8 {
    var params: Parameters = try .parse(contents);
    params.start += start_offset;

    const password = try gpa.alloc(u8, params.length);

    for (0..params.length) |i| {
        password[i] = charAtIndex(params.seed, i + params.start - 1);
    }

    return password;
}

fn part2(gpa: std.mem.Allocator, contents: []const u8) ![]const u8 {
    return try generatePasswordFast(gpa, contents, 100000000000000);
}

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const gpa: std.mem.Allocator = init.gpa;
    const io = init.io;

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        io,
        "day8/input.txt",
        arena,
        .limited(1024 * 1024),
    );

    const password_part1 = try part1(gpa, contents);
    defer gpa.free(password_part1);
    std.debug.print("Part1: {s}\n", .{password_part1});

    const password_part2 = try part2(gpa, contents);
    defer gpa.free(password_part2);
    std.debug.print("Part2: {s}\n", .{password_part2});
}

const contents_testing =
    \\Seed: abcde
    \\Password start: 60
    \\Password length: 8
;

const contents_custom =
    \\Seed: 012345
    \\Password start: 1
    \\Password length: 21
;

test "Part 1" {
    const gpa = std.testing.allocator;

    const password = try part1(gpa, contents_testing);
    defer gpa.free(password);

    try std.testing.expectEqualStrings("dceacbed", password);
}

test generatePasswordFast {
    const gpa = std.testing.allocator;

    const password = try generatePasswordFast(gpa, contents_custom, 0);
    defer gpa.free(password);

    try std.testing.expectEqualStrings("012345021432054312054", password);
}

test "Part 2" {
    const gpa = std.testing.allocator;

    const password = try part2(gpa, contents_testing);
    defer gpa.free(password);

    try std.testing.expectEqualStrings("edebcaac", password);
}
