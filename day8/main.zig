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

fn part2(gpa: std.mem.Allocator, contents: []const u8) ![]const u8 {
    _ = gpa;
    _ = contents;

    return "";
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
    std.debug.print("Part2: {s}\n", .{try part2(gpa, contents)});
}

const contents_testing =
    \\Seed: abcde
    \\Password start: 60
    \\Password length: 8
;

test "Part 1" {
    const gpa = std.testing.allocator;

    const password = try part1(gpa, contents_testing);
    defer gpa.free(password);

    try std.testing.expectEqualStrings("dceacbed", password);
}
