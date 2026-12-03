const std = @import("std");

const Pos = struct {
    x: usize,
    y: usize,
};

const Map = struct {
    contents: []const u8,
    length: usize,
    size: usize,
    stride: usize,

    pub fn init(contents: []const u8) @This() {
        const length = std.mem.findNone(u8, contents, "#.\n\r") orelse contents.len;
        const size = std.mem.findScalar(u8, contents, '\n') orelse unreachable;
        const stride = std.mem.findAnyPos(u8, contents, size, "#.") orelse unreachable;

        return .{
            .contents = contents,
            .length = length,
            .size = size,
            .stride = stride,
        };
    }

    pub fn indexFromPos(self: @This(), x: usize, y: usize) usize {
        return x + y * self.stride;
    }

    pub fn isTreeAt(self: @This(), x: usize, y: usize) bool {
        return self.contents[self.indexFromPos(x, y)] == '#';
    }

    pub fn findNextTreeAlongX(self: @This(), x_start: usize, y: usize) ?usize {
        for (x_start..self.size) |x| {
            if (self.isTreeAt(x, y)) return x;
        }

        return null;
    }

    pub fn findNextTreeAlongY(self: @This(), x: usize, y_start: usize) ?usize {
        for (y_start..self.size) |y| {
            if (self.isTreeAt(x, y)) return y;
        }

        return null;
    }

    pub fn findNextTree(self: @This(), x_start: usize, y_start: usize) ?Pos {
        if (self.findNextTreeAlongX(x_start, y_start)) |x| {
            return .{ .x = x, .y = y_start };
        }

        for (y_start + 1..self.size) |y| {
            for (0..self.size) |x| {
                if (self.isTreeAt(x, y)) {
                    return .{ .x = x, .y = y };
                }
            }
        }

        return null;
    }
};

const TreeIterator = struct {
    map: Map,
    pos: ?Pos,

    pub fn init(map: Map) @This() {
        return .{
            .map = map,
            .pos = map.findNextTree(0, 0),
        };
    }

    pub fn next(self: *@This()) ?Pos {
        if (self.pos) |current| {
            self.pos = self.map.findNextTree(current.x + 1, current.y);
            return current;
        }

        return null;
    }
};

fn findNumberOfSquaresAtPos(map: Map, pos: Pos) u32 {
    const larger = if (pos.x >= pos.y) pos.x else pos.y;
    const max_growth = map.size - larger;

    var count: u32 = 0;

    for (1..max_growth) |i| {
        const corner_tr = map.isTreeAt(pos.x + i, pos.y);
        const corner_bl = map.isTreeAt(pos.x, pos.y + i);
        const corner_br = map.isTreeAt(pos.x + i, pos.y + i);
        if (corner_tr and corner_bl and corner_br) {
            count += 1;
        }
    }

    return count;
}

fn part1(contents: []const u8) u32 {
    const map: Map = .init(contents);

    var it: TreeIterator = .init(map);

    var count: u32 = 0;

    while (it.next()) |pos| {
        count += findNumberOfSquaresAtPos(map, pos);
    }

    return count;
}

pub fn main(init: std.process.Init) !void {
    const arena: std.mem.Allocator = init.arena.allocator();
    const io = init.io;

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        io,
        "day3/input.txt",
        arena,
        .limited(1024 * 1024),
    );

    std.debug.print("Part1: {}\n", .{part1(contents)});
    // std.debug.print("Part2: {}\n", .{part2(contents)});
}

test {
    try std.testing.expectEqual(1, part1("#...#\n.....\n.....\n.....\n#...#"));
    try std.testing.expectEqual(1, part1(".#..#\n.....\n.....\n.#..#\n....."));
    try std.testing.expectEqual(1, part1("#.###\n.##.#\n##.##\n.#.#.\n.##.#"));
    try std.testing.expectEqual(2, part1("#..#\n.##.\n.##.\n#..#"));
    try std.testing.expectEqual(5, part1("#.#.#\n.....\n#.#.#\n.....\n#.#.#"));
    try std.testing.expectEqual(30, part1("#####\n#####\n#####\n#####\n#####"));
}
