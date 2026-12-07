const std = @import("std");

const Graph = struct {
    const Map = std.AutoHashMapUnmanaged(usize, std.ArrayList(usize));

    connections: Map,

    pub fn parse(gpa: std.mem.Allocator, contents: []const u8) !@This() {
        var connections: Map = .empty;

        var line_it = std.mem.tokenizeAny(u8, contents, "\n\r ");
        while (line_it.next()) |token| {
            var num_it = std.mem.tokenizeAny(u8, token, "-,");

            const first = try std.fmt.parseUnsigned(
                usize,
                num_it.next() orelse unreachable,
                10,
            );

            while (num_it.next()) |num_str| {
                const id = try std.fmt.parseUnsigned(usize, num_str, 10);
                try addConnection(gpa, &connections, first, id);
            }
        }

        return .{
            .connections = connections,
        };
    }

    fn addDirectionalConnection(gpa: std.mem.Allocator, connections: *Map, from_id: usize, to_id: usize) !void {
        if (connections.getPtr(from_id)) |list| {
            try list.append(gpa, to_id);
        } else {
            var list = (try connections.getOrPutValue(gpa, from_id, .empty)).value_ptr;
            try list.append(gpa, to_id);
        }
    }

    fn addConnection(gpa: std.mem.Allocator, connections: *Map, id1: usize, id2: usize) !void {
        try addDirectionalConnection(gpa, connections, id1, id2);
        try addDirectionalConnection(gpa, connections, id2, id1);
    }

    pub fn deinit(self: *@This(), gpa: std.mem.Allocator) void {
        var it = self.connections.valueIterator();
        while (it.next()) |list| {
            list.deinit(gpa);
        }

        self.connections.deinit(gpa);
    }

    pub fn getAdjacent(self: @This(), id: usize) []usize {
        return self.connections.get(id).?.items;
    }

    /// Finds the ID which is adjacent to `previous` but not `avoid`.
    /// The adjacent ID must also only have <=3 adjacent neighbors itself.
    /// Designed for finding IDs of points along the edge.
    pub fn findIdWith1Shared(self: @This(), previous: usize, avoid: usize) usize {
        const connections = self.getAdjacent(previous);
        for (connections) |id| {
            if (id == avoid) continue;

            const num_connections = self.getAdjacent(id).len;
            if (num_connections <= 3) {
                return id;
            }
        }

        unreachable;
    }

    /// Finds the ID which is adjacent to both `id1` and `id2` but not `avoid`.
    /// Designed for use on inner points (NOT edges).
    pub fn findIdWith2Shared(self: @This(), id1: usize, id2: usize, avoid: usize) usize {
        const adjacent1 = self.getAdjacent(id1);
        const adjacent2 = self.getAdjacent(id2);

        for (adjacent1) |id| {
            if (id == avoid) continue;

            if (std.mem.findScalar(usize, adjacent2, id) != null) {
                return id;
            }
        }

        unreachable;
    }
};

const Pos = struct {
    x: i64,
    y: i64,

    const zero: Pos = .{ .x = 0, .y = 0 };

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

const Transform = struct {
    rotate: usize,
    mirror: bool,
};

const nil_id = 0;

const Grid = struct {
    data: []usize,
    length: i64,

    pub fn init(gpa: std.mem.Allocator, length: usize) !@This() {
        const data = try gpa.alloc(usize, length * length);
        @memset(data, nil_id);

        return .{
            .data = data,
            .length = @intCast(length),
        };
    }

    pub fn deinit(self: *@This(), gpa: std.mem.Allocator) void {
        gpa.free(self.data);
    }

    pub fn getAt(self: @This(), x: i64, y: i64) usize {
        std.debug.assert(x >= 0 and y >= 0);
        std.debug.assert(x < self.length and y < self.length);

        return self.data[@intCast(x + y * self.length)];
    }

    pub fn setAt(self: @This(), x: i64, y: i64, id: usize) void {
        std.debug.assert(x >= 0 and y >= 0);
        std.debug.assert(x < self.length and y < self.length);

        self.data[@intCast(x + y * self.length)] = id;
    }

    /// Finds x-value of the first `nil_id` in the row.
    /// Returns `null` if the row is full.
    pub fn findNilInRow(self: @This(), y: i64) ?i64 {
        for (0..@intCast(self.length)) |i| {
            const x: i64 = @intCast(i);
            if (self.getAt(x, y) == nil_id) {
                return x;
            }
        }

        return null;
    }

    pub fn findPosOfIds(self: @This(), id_list: [4]usize) [4]Pos {
        var pos_list: [4]Pos = undefined;

        for (self.data, 0..) |id, i| {
            if (std.mem.findScalar(usize, &id_list, id)) |pos_list_idx| {
                const data_idx: i64 = @intCast(i);
                pos_list[pos_list_idx] = .{
                    .x = @mod(data_idx, self.length),
                    .y = @divTrunc(data_idx, self.length),
                };
            }
        }

        return pos_list;
    }

    fn applyTransformation(self: @This(), transform: Transform, pos_list: [4]Pos) [4]Pos {
        var out_list = pos_list;

        if (transform.mirror) {
            for (&out_list) |*pos| {
                pos.x = self.length - 1 - pos.x;
            }
        }

        for (0..transform.rotate) |_| {
            for (&out_list) |*pos| {
                const tmp = pos.*;
                pos.* = .{
                    .x = self.length - 1 - tmp.y,
                    .y = tmp.x,
                };
            }
        }

        return out_list;
    }

    pub fn debugPrint(self: @This()) void {
        for (0..@intCast(self.length)) |i| {
            for (0..@intCast(self.length - 1)) |j| {
                std.debug.print("{}--", .{self.getAt(@intCast(j), @intCast(i))});
            }
            std.debug.print("{}\n", .{self.getAt(self.length - 1, @intCast(i))});

            if (i < self.length - 1) {
                for (0..@intCast(self.length - 1)) |_| {
                    std.debug.print("|  ", .{});
                }

                std.debug.print("|\n", .{});
            }
        }
    }
};

fn floodFill(graph: Graph, grid: Grid) void {
    // Find a corner
    var corner: usize = undefined;
    var connections_it = graph.connections.iterator();

    while (connections_it.next()) |entry| {
        if (entry.value_ptr.items.len == 2) {
            corner = entry.key_ptr.*;
            break;
        }
    }

    grid.setAt(0, 0, corner);

    // Set values adjacent to corner
    {
        const connections = graph.getAdjacent(corner);
        grid.setAt(1, 0, connections[0]);
        grid.setAt(0, 1, connections[1]);
    }

    // Fill left edge
    for (2..@intCast(grid.length)) |i| {
        const y: i64 = @intCast(i);
        const previous = grid.getAt(0, y - 1);
        const opposite = grid.getAt(0, y - 2);

        grid.setAt(0, y, graph.findIdWith1Shared(previous, opposite));
    }

    // Fill top edge
    for (2..@intCast(grid.length)) |i| {
        const x: i64 = @intCast(i);
        const previous = grid.getAt(x - 1, 0);
        const opposite = grid.getAt(x - 2, 0);

        grid.setAt(x, 0, graph.findIdWith1Shared(previous, opposite));
    }

    // Fill remaining
    var keep_going = true;
    while (keep_going) {
        keep_going = false;

        for (1..@intCast(grid.length)) |i| {
            const y: i64 = @intCast(i);

            if (grid.findNilInRow(y)) |x| {
                keep_going = true;

                const id1 = grid.getAt(x, y - 1);
                const id2 = grid.getAt(x - 1, y);
                const avoid = grid.getAt(x - 1, y - 1);

                grid.setAt(x, y, graph.findIdWith2Shared(id1, id2, avoid));
            }
        }
    }
}

fn part1(gpa: std.mem.Allocator, contents: []const u8) !usize {
    var graph: Graph = try .parse(gpa, contents);
    defer graph.deinit(gpa);
    var grid: Grid = try .init(gpa, std.math.sqrt(graph.connections.size));
    defer grid.deinit(gpa);

    floodFill(graph, grid);

    const half = grid.length >> 1;
    return grid.getAt(half, half);
}

fn getMatchingOffset(pos_list: []const Pos, target_list: []const Pos) ?Pos {
    const offset = target_list[0].sub(pos_list[0]);

    for (pos_list[1..], target_list[1..]) |pos, target| {
        const translated = pos.add(offset);
        if (!translated.eql(target)) return null;
    }

    return offset;
}

fn part2(gpa: std.mem.Allocator, contents: []const u8, target_list: [3]Pos, target_id: usize) !Pos {
    var graph: Graph = try .parse(gpa, contents);
    defer graph.deinit(gpa);
    var grid: Grid = try .init(gpa, std.math.sqrt(graph.connections.size));
    defer grid.deinit(gpa);

    floodFill(graph, grid);
    const pos_list = grid.findPosOfIds(.{ 1, 2, 3, target_id });

    for (0..4) |r| {
        for (0..2) |m| {
            const transform: Transform = .{
                .rotate = r,
                .mirror = m == 1,
            };

            const transformed = grid.applyTransformation(transform, pos_list);
            if (getMatchingOffset(transformed[0..3], &target_list)) |offset| {
                return transformed[3].add(offset);
            }
        }
    }

    return .{ .x = 0, .y = 0 };
}

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const arena: std.mem.Allocator = init.arena.allocator();
    const io = init.io;

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        io,
        "day6/input.txt",
        arena,
        .limited(1024 * 1024),
    );

    std.debug.print("Part1: {}\n", .{try part1(gpa, contents)});

    const pos_list: [3]Pos = .{
        .{ .x = 47, .y = 30 },
        .{ .x = 29, .y = 59 },
        .{ .x = 56, .y = 35 },
    };
    const part2_result = try part2(gpa, contents, pos_list, 2026);
    std.debug.print("Part2: {},{}\n", .{ part2_result.x, part2_result.y });
}

const contents_testing = "7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8-3";

test "Part 1" {
    const gpa = std.testing.allocator;
    try std.testing.expectEqual(6, try part1(gpa, contents_testing));
}

test "Part 2" {
    const gpa = std.testing.allocator;

    const pos_list: [3]Pos = .{
        .{ .x = 11, .y = 20 },
        .{ .x = 10, .y = 22 },
        .{ .x = 12, .y = 20 },
    };

    try std.testing.expectEqual(
        Pos{ .x = 12, .y = 22 },
        try part2(gpa, contents_testing, pos_list, 7),
    );
}
