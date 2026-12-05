const std = @import("std");

const Replace = struct {
    before: usize,
    after: usize,
};

const Button = union(enum) {
    append: usize,
    mul: usize,
    div: usize,
    replace: Replace,
    oct: void,
    bksp: void,

    pub fn parse(token: []const u8) !@This() {
        switch (token[0]) {
            '*' => {
                const value = try std.fmt.parseUnsigned(usize, token[1..], 10);
                return .{ .mul = value };
            },
            '/' => {
                const value = try std.fmt.parseUnsigned(usize, token[1..], 10);
                return .{ .div = value };
            },
            'o' => {
                return .oct;
            },
            'b' => {
                return .bksp;
            },
            else => {
                if (token.len == 1) {
                    return .{ .append = @intCast(token[0] - '0') };
                } else {
                    return .{ .replace = .{
                        .before = @intCast(token[0] - '0'),
                        .after = @intCast(token[token.len - 1] - '0'),
                    } };
                }
            },
        }
    }

    pub fn press(self: @This(), in: usize) usize {
        var time = in;

        switch (self) {
            .append => |value| {
                time *= 10;
                time += value;
            },
            .mul => |value| {
                time *= value;
            },
            .div => |value| {
                time = @divTrunc(time, value);
            },
            .replace => |replace| {
                if (time == 0 and replace.before == 0) { // Edge case
                    time = replace.after;
                } else {
                    var out: usize = 0;
                    var pos: usize = 1;

                    while (time > 0) {
                        var digit = @mod(time, 10);
                        time = @divTrunc(time, 10);

                        if (digit == replace.before) digit = replace.after;

                        out += pos * digit;
                        pos *= 10;
                    }

                    time = out;
                }
            },
            .oct => {
                var octal: usize = 0;
                var pos: usize = 1;

                while (time > 0) {
                    const remainder = @mod(time, 8);
                    time = @divTrunc(time, 8);

                    octal += pos * remainder;
                    pos *= 10;
                }

                time = octal;
            },
            .bksp => {
                time = @divFloor(time, 10);
            },
        }

        return time;
    }
};

const Microwave = struct {
    buttons: []Button,

    pub fn init(gpa: std.mem.Allocator, contents: []const u8) !@This() {
        var buttons: std.ArrayList(Button) = .empty;
        errdefer buttons.deinit(gpa);

        var it = std.mem.tokenizeAny(u8, contents, "[]\n\r ");
        while (it.next()) |token| {
            try buttons.append(gpa, try .parse(token));
        }

        return .{
            .buttons = try buttons.toOwnedSlice(gpa),
        };
    }

    pub fn deinit(self: *@This(), gpa: std.mem.Allocator) void {
        gpa.free(self.buttons);
    }
};

fn Permute(comptime len: comptime_int) type {
    return struct {
        buttons: []Button,
        indices: [len]usize = @splat(0),

        pub fn init(buttons: []Button) @This() {
            return .{ .buttons = buttons };
        }

        pub fn next(self: *@This()) ?usize {
            if (self.indices[len - 1] >= self.buttons.len) return null;

            var time: usize = 0;
            for (self.indices) |idx| {
                time = self.buttons[idx].press(time);
            }

            var carry: usize = 1;
            for (&self.indices, 0..) |*idx, i| {
                idx.* += carry;

                if (i + 1 == len) break;

                if (idx.* >= self.buttons.len) {
                    carry = 1;
                    idx.* = 0;
                } else {
                    carry = 0;
                }
            }

            return time;
        }
    };
}

fn part1(gpa: std.mem.Allocator, contents: []const u8) !usize {
    var microwave: Microwave = try .init(gpa, contents);
    defer microwave.deinit(gpa);

    var found: std.ArrayList(usize) = .empty;
    defer found.deinit(gpa);

    var sum: usize = 0;

    inline for (0..3) |i| {
        var permute: Permute(i + 1) = .init(microwave.buttons);
        while (permute.next()) |time| {
            const not_found = std.mem.findScalar(usize, found.items, time) == null;

            if (time != 0 and not_found) {
                try found.append(gpa, time);
                sum += time;
            }
        }
    }

    return sum;
}

fn part2(gpa: std.mem.Allocator, contents: []const u8) !usize {
    var microwave: Microwave = try .init(gpa, contents);
    defer microwave.deinit(gpa);

    // BFS

    var queue: std.ArrayList(usize) = .empty;
    defer queue.deinit(gpa);
    var searched: std.ArrayList(usize) = .empty;
    defer searched.deinit(gpa);

    try queue.append(gpa, 0);

    while (queue.items.len > 0) {
        const start = queue.orderedRemove(0);
        try searched.append(gpa, start);

        for (microwave.buttons) |button| {
            const next = button.press(start);

            if (next > 9999) continue;

            if (std.mem.findScalar(usize, queue.items, next) != null) {
                continue;
            }

            if (std.mem.findScalar(usize, searched.items, next) != null) {
                continue;
            }

            try queue.append(gpa, next);
        }
    }

    var sum: usize = 0;
    for (searched.items) |time| {
        sum += time;
    }

    return sum;
}

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const arena: std.mem.Allocator = init.arena.allocator();
    const io = init.io;

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        io,
        "day5/input.txt",
        arena,
        .limited(1024 * 1024),
    );

    std.debug.print("Part1: {}\n", .{try part1(gpa, contents)});
    std.debug.print("Part2: {}\n", .{try part2(gpa, contents)});
}

test "Button types" {
    const append: Button = .{ .append = 3 };
    try std.testing.expectEqual(33, append.press(3));

    const mul: Button = .{ .mul = 11 };
    try std.testing.expectEqual(1353, mul.press(123));

    const div: Button = .{ .div = 7 };
    try std.testing.expectEqual(16, div.press(118));

    var replace: Button = .{ .replace = .{ .before = 1, .after = 8 } };
    try std.testing.expectEqual(808, replace.press(101));
    replace = .{ .replace = .{ .before = 0, .after = 8 } };
    try std.testing.expectEqual(8, replace.press(0));

    const oct: Button = .oct;
    try std.testing.expectEqual(173, oct.press(123));
    try std.testing.expectEqual(255, oct.press(173));
    try std.testing.expectEqual(1465, oct.press(821));

    const bksp: Button = .bksp;
    try std.testing.expectEqual(2, bksp.press(26));
    try std.testing.expectEqual(0, bksp.press(2));
    try std.testing.expectEqual(0, bksp.press(0));
}

test "Part 1" {
    const gpa = std.testing.allocator;

    const contents = "[9] [*9] [/2] [1->9] [oct] [bksp]";
    try std.testing.expectEqual(4268, try part1(gpa, contents));
}

test "Part 2" {
    const gpa = std.testing.allocator;

    const contents = "[9] [*9] [/2] [1->9] [oct] [bksp]";
    std.debug.print("part2: '{s}'\n", .{contents});
    try std.testing.expectEqual(35332647, try part2(gpa, contents));
}
