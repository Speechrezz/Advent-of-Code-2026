const std = @import("std");

const Graph = struct {
    // connections: []Connection,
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

    pub fn findNextIdOnEdge(self: @This(), previous: usize, opposite: usize) usize {
        const connections = self.connections.get(previous).?.items;
        for (connections) |id| {
            if (id == opposite) continue;

            const num_connections = self.getAdjacent(id).len;
            if (num_connections <= 3) {
                return id;
            }
        }

        unreachable;
    }

    pub fn findIdWithShared(self: @This(), id1: usize, id2: usize, avoid: usize) usize {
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

    pub fn getAtChecked(self: @This(), x: i64, y: i64) ?usize {
        if (x < 0 or y < 0) return null;
        if (x >= self.length or y >= self.length) return null;

        const id = self.getAt(x, y);
        if (id == nil_id) return null;

        return id;
    }

    pub fn setAt(self: @This(), x: i64, y: i64, id: usize) void {
        std.debug.assert(x >= 0 and y >= 0);
        std.debug.assert(x < self.length and y < self.length);

        self.data[@intCast(x + y * self.length)] = id;
    }

    pub fn isCorner(self: @This(), x: i64, y: i64) bool {
        std.debug.assert(x >= 0 and y >= 0);
        std.debug.assert(x < self.length and y < self.length);

        const is_tl = x == 0 and y == 0;
        const is_tr = x == self.length - 1 and y == 0;
        const is_br = x == self.length - 1 and y == self.length - 1;
        const is_bl = x == 0 and y == self.length - 1;

        return is_tl or is_tr or is_br or is_bl;
    }

    pub fn findNilInRow(self: @This(), y: i64) ?i64 {
        for (0..@intCast(self.length)) |i| {
            const x: i64 = @intCast(i);
            if (self.getAt(x, y) == nil_id) {
                return x;
            }
        }

        return null;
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

const Pos = struct {
    x: i64,
    y: i64,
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
        const connections = graph.connections.get(corner).?.items;
        grid.setAt(1, 0, connections[0]);
        grid.setAt(0, 1, connections[1]);
    }

    // Fill left edge
    for (2..@intCast(grid.length)) |i| {
        const y: i64 = @intCast(i);
        const previous = grid.getAt(0, y - 1);
        const opposite = grid.getAt(0, y - 2);

        grid.setAt(0, y, graph.findNextIdOnEdge(previous, opposite));
    }

    // Fill top edge
    for (2..@intCast(grid.length)) |i| {
        const x: i64 = @intCast(i);
        const previous = grid.getAt(x - 1, 0);
        const opposite = grid.getAt(x - 2, 0);

        grid.setAt(x, 0, graph.findNextIdOnEdge(previous, opposite));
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

                grid.setAt(x, y, graph.findIdWithShared(id1, id2, avoid));
            }
        }
    }
}

fn part1(gpa: std.mem.Allocator, contents: []const u8) !usize {
    var graph: Graph = try .parse(gpa, contents);
    defer graph.deinit(gpa);

    const length: usize = std.math.sqrt(graph.connections.size);

    var grid: Grid = try .init(gpa, length);
    defer grid.deinit(gpa);

    floodFill(graph, grid);

    const half = grid.length >> 1;
    return grid.getAt(half, half);
}

fn part2(gpa: std.mem.Allocator, contents: []const u8) !usize {
    _ = gpa;
    _ = contents;
    return 0;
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
    std.debug.print("Part2: {}\n", .{try part2(gpa, contents)});
}

const contents_testing = "7-8\n6-9,8\n1-4,6\n5-7,6,2\n9-2,4\n3-1\n8-3";

test "Part 1" {
    const gpa = std.testing.allocator;

    var graph: Graph = try .parse(gpa, contents_testing);
    defer graph.deinit(gpa);
    std.debug.print("{s}\n", .{contents_testing});
    std.debug.print("connections=\n", .{});
    var it = graph.connections.iterator();
    while (it.next()) |entry| {
        std.debug.print("  {}->{any}\n", .{ entry.key_ptr.*, entry.value_ptr.items });
    }

    try std.testing.expectEqual(6, try part1(gpa, contents_testing));
}
