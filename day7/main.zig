const std = @import("std");

const Point = struct {
    x: i64,
    y: i64,

    const zero: Point = .{ .x = 0, .y = 0 };

    pub fn eql(self: @This(), other: @This()) bool {
        return self.x == other.x and self.y == other.y;
    }

    pub fn add(self: @This(), other: @This()) @This() {
        return .{
            .x = self.x + other.x,
            .y = self.y + other.y,
        };
    }

    pub fn sub(self: @This(), other: @This()) @This() {
        return .{
            .x = self.x - other.x,
            .y = self.y - other.y,
        };
    }
};

const Position = union(enum) {
    at: Point,
    from: struct { offset: Point, id: []const u8 },
    between: [2][]const u8,
};

const PositionKind = std.meta.Tag(Position);

const Instruction = struct {
    id: []const u8,
    pos: Position,

    pub fn parse(line: []const u8) !@This() {
        var pos_kind: PositionKind = .between;
        if (std.mem.find(u8, line, "at") != null) {
            pos_kind = .at;
        } else if (std.mem.find(u8, line, "from") != null) {
            pos_kind = .from;
        }

        var it = std.mem.tokenizeAny(u8, line, ", ");

        const id = it.next().?;
        _ = it.next();

        const pos = switch (pos_kind) {
            .at => try parsePositionAt(&it),
            .from => try parsePositionFrom(&it),
            .between => try parsePositionBetween(&it),
        };

        return .{
            .id = id,
            .pos = pos,
        };
    }

    fn parsePositionAt(it: *std.mem.TokenIterator(u8, .any)) !Position {
        _ = it.next();
        const x = try std.fmt.parseInt(i64, it.next().?, 10);
        const y = try std.fmt.parseInt(i64, it.next().?, 10);

        return .{ .at = .{ .x = x, .y = y } };
    }

    fn parsePositionFrom(it: *std.mem.TokenIterator(u8, .any)) !Position {
        const x = try std.fmt.parseInt(i64, it.next().?, 10);
        const y = try std.fmt.parseInt(i64, it.next().?, 10);
        _ = it.next();
        const id = it.next().?;

        return .{ .from = .{
            .offset = .{ .x = x, .y = y },
            .id = id,
        } };
    }

    fn parsePositionBetween(it: *std.mem.TokenIterator(u8, .any)) !Position {
        _ = it.next();
        const id1 = it.next().?;
        _ = it.next();
        const id2 = it.next().?;

        return .{ .between = .{ id1, id2 } };
    }
};

const Instructions = struct {
    const LineFromId = std.StringArrayHashMapUnmanaged(usize);

    list: []Instruction,
    line_from_id: LineFromId,

    pub fn init(gpa: std.mem.Allocator, contents: []const u8) !@This() {
        var list: std.ArrayList(Instruction) = .empty;
        errdefer list.deinit(gpa);
        var line_from_id: LineFromId = .empty;
        errdefer line_from_id.deinit(gpa);

        var it = std.mem.tokenizeAny(u8, contents, "\n\r");

        while (it.next()) |line| {
            const instruction: Instruction = try .parse(line);
            try line_from_id.put(gpa, instruction.id, list.items.len);
            try list.append(gpa, instruction);
        }

        return .{
            .list = try list.toOwnedSlice(gpa),
            .line_from_id = line_from_id,
        };
    }

    pub fn deinit(self: *@This(), gpa: std.mem.Allocator) void {
        gpa.free(self.list);
        self.line_from_id.deinit(gpa);
    }

    pub fn getPointOfId(self: @This(), id: []const u8) Point {
        const line_idx = self.line_from_id.get(id).?;
        const instruction = self.list[line_idx];

        switch (instruction.pos) {
            .at => |point| {
                return point;
            },
            .from => |from| {
                const point = self.getPointOfId(from.id);
                return point.add(from.offset);
            },
            .between => |ids| {
                const point1 = self.getPointOfId(ids[0]);
                const point2 = self.getPointOfId(ids[1]);
                const sum = point1.add(point2);

                return .{
                    .x = @divTrunc(sum.x, 2),
                    .y = @divTrunc(sum.y, 2),
                };
            },
        }
    }
};

fn part1(gpa: std.mem.Allocator, contents: []const u8) !Point {
    var instructions: Instructions = try .init(gpa, contents);
    defer instructions.deinit(gpa);

    return instructions.getPointOfId("SHOVEL");
}

fn part2(gpa: std.mem.Allocator, contents: []const u8) !Point {
    var instructions: Instructions = try .init(gpa, contents);
    defer instructions.deinit(gpa);

    return instructions.getPointOfId("X");
}

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const gpa: std.mem.Allocator = init.gpa;
    const io = init.io;

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        io,
        "day7/input.txt",
        arena,
        .limited(1024 * 1024),
    );

    const point1 = try part1(gpa, contents);
    std.debug.print("Part1: {},{}\n", .{ point1.x, point1.y });

    const point2 = try part2(gpa, contents);
    std.debug.print("Part2: {},{}\n", .{ point2.x, point2.y });
}

const contents_testing =
    \\A is at 10606,13707
    \\B is +17,-161 from A
    \\C is -91,+60 from D
    \\E is at 10379,13888
    \\G is +0,-0 from H
    \\SHOVEL is between F and C
    \\F is at 9960,13817
    \\D is between E and B
;

test "Part 1" {
    const gpa = std.testing.allocator;
    const shovel_point: Point = .{ .x = 10185, .y = 13797 };
    try std.testing.expectEqual(shovel_point, try part1(gpa, contents_testing));
}
