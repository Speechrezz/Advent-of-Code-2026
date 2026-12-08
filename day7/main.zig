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

    pub fn mulScalar(self: @This(), scalar: i64) @This() {
        return .{
            .x = scalar * self.x,
            .y = scalar * self.y,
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
    const LinesFromId = std.StringArrayHashMapUnmanaged(std.ArrayList(usize));

    list: []Instruction,
    lines_from_id: LinesFromId,
    reverse_lines_from_id: LinesFromId,

    pub fn init(gpa: std.mem.Allocator, contents: []const u8) !@This() {
        var list: std.ArrayList(Instruction) = .empty;
        errdefer list.deinit(gpa);
        var lines_from_id: LinesFromId = .empty;
        errdefer lines_from_id.deinit(gpa);
        var reverse_lines_from_id: LinesFromId = .empty;
        errdefer reverse_lines_from_id.deinit(gpa);

        var it = std.mem.tokenizeAny(u8, contents, "\n\r");

        while (it.next()) |line| {
            const instruction: Instruction = try .parse(line);

            try appendLineToMap(gpa, &lines_from_id, instruction.id, list.items.len);

            switch (instruction.pos) {
                .from => |from| {
                    try appendLineToMap(gpa, &reverse_lines_from_id, from.id, list.items.len);
                },
                .between => |ids| {
                    for (ids) |id| {
                        try appendLineToMap(gpa, &reverse_lines_from_id, id, list.items.len);
                    }
                },
                else => {},
            }

            try list.append(gpa, instruction);
        }

        return .{
            .list = try list.toOwnedSlice(gpa),
            .lines_from_id = lines_from_id,
            .reverse_lines_from_id = reverse_lines_from_id,
        };
    }

    pub fn deinit(self: *@This(), gpa: std.mem.Allocator) void {
        gpa.free(self.list);

        for (self.lines_from_id.values()) |*lines| {
            lines.deinit(gpa);
        }
        self.lines_from_id.deinit(gpa);

        for (self.reverse_lines_from_id.values()) |*lines| {
            lines.deinit(gpa);
        }
        self.reverse_lines_from_id.deinit(gpa);
    }

    fn appendLineToMap(gpa: std.mem.Allocator, map: *LinesFromId, id: []const u8, line_idx: usize) !void {
        const lines = (try map.getOrPutValue(gpa, id, .empty)).value_ptr;
        try lines.append(gpa, line_idx);
    }

    pub fn shallowSearch(self: @This(), id: []const u8) Point {
        const line_idx = self.lines_from_id.get(id).?.items[0];
        const instruction = self.list[line_idx];

        switch (instruction.pos) {
            .at => |point| {
                return point;
            },
            .from => |from| {
                const point = self.shallowSearch(from.id);
                return point.add(from.offset);
            },
            .between => |ids| {
                const point1 = self.shallowSearch(ids[0]);
                const point2 = self.shallowSearch(ids[1]);
                const sum = point1.add(point2);

                return .{
                    .x = @divTrunc(sum.x, 2),
                    .y = @divTrunc(sum.y, 2),
                };
            },
        }
    }

    const SearchCtx = struct {
        gpa: std.mem.Allocator,
        points: std.StringHashMapUnmanaged(?Point) = .empty,
        stack: std.ArrayList([]const u8) = .empty,

        pub fn deinit(self: *@This()) void {
            self.points.deinit(self.gpa);
            self.stack.deinit(self.gpa);
        }
    };

    fn processInstruction(self: @This(), ctx: *SearchCtx, instruction: Instruction) !?Point {
        switch (instruction.pos) {
            .at => |point| {
                return point;
            },
            .from => |from| {
                const point = try self.deepSearchStep(ctx, from.id) orelse return null;
                return point.add(from.offset);
            },
            .between => |ids| {
                const point1 = try self.deepSearchStep(ctx, ids[0]) orelse return null;
                const point2 = try self.deepSearchStep(ctx, ids[1]) orelse return null;
                const sum = point1.add(point2);

                return .{
                    .x = @divTrunc(sum.x, 2),
                    .y = @divTrunc(sum.y, 2),
                };
            },
        }
    }

    fn processInstructionReverse(
        self: @This(),
        ctx: *SearchCtx,
        instruction: Instruction,
        target_id: []const u8,
    ) !?Point {
        switch (instruction.pos) {
            .from => |from| {
                const point = try self.deepSearchStep(ctx, instruction.id) orelse return null;
                return point.sub(from.offset);
            },
            .between => |ids| {
                const point = try self.deepSearchStep(ctx, instruction.id) orelse return null;

                const id_other = if (ids[0].ptr == target_id.ptr) ids[1] else ids[0];
                const point_other = try self.deepSearchStep(ctx, id_other) orelse return null;

                return point.mulScalar(2).sub(point_other);
            },
            else => unreachable,
        }
    }

    fn deepSearchStep(self: @This(), ctx: *SearchCtx, id: []const u8) std.mem.Allocator.Error!?Point {
        std.debug.print("\ndeepSearchStep({s}): stack=\n  ", .{id});
        for (ctx.stack.items) |stack_id| {
            std.debug.print("{s}, ", .{stack_id});
        }
        std.debug.print("\n", .{});

        // Check already found points
        if (ctx.points.get(id)) |point| {
            return point;
        }

        // Prevent circular searches
        for (ctx.stack.items) |stack_id| {
            if (stack_id.ptr == id.ptr) return null;
        }

        try ctx.stack.append(ctx.gpa, id);
        defer _ = ctx.stack.pop();

        // Find point by processing the instruction
        if (self.lines_from_id.get(id)) |line_indices| {
            // std.debug.print("  lines={any}\n", .{line_indices.items});

            for (line_indices.items) |line_idx| {
                const instruction = self.list[line_idx];
                const point = try self.processInstruction(ctx, instruction) orelse continue;
                try ctx.points.put(ctx.gpa, id, point);
                return point;
            }
        }

        // Find point by processing the instruction in reverse
        if (self.reverse_lines_from_id.get(id)) |line_indices| {
            // std.debug.print("  rev_lines={any}\n", .{line_indices.items});

            for (line_indices.items) |line_idx| {
                const instruction = self.list[line_idx];
                const point = try self.processInstructionReverse(ctx, instruction, id) orelse continue;
                try ctx.points.put(ctx.gpa, id, point);
                return point;
            }
        }

        try ctx.points.put(ctx.gpa, id, null);
        return null;
    }

    pub fn deepSearch(self: @This(), gpa: std.mem.Allocator, id: []const u8) !Point {
        var ctx: SearchCtx = .{ .gpa = gpa };
        defer ctx.deinit();

        return (try self.deepSearchStep(&ctx, id)).?;
    }
};

fn part1(gpa: std.mem.Allocator, contents: []const u8) !Point {
    var instructions: Instructions = try .init(gpa, contents);
    defer instructions.deinit(gpa);

    return instructions.shallowSearch("SHOVEL");
}

fn part2(gpa: std.mem.Allocator, contents: []const u8) !Point {
    var instructions: Instructions = try .init(gpa, contents);
    defer instructions.deinit(gpa);

    return instructions.deepSearch(gpa, "X");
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
