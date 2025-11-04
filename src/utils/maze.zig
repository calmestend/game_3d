const std = @import("std");
const fastRandom = @import("random.zig").fastRandom;
const c = @import("../c.zig").c;

pub const CellType = enum { EMPTY, WALL, FLOOR, VISITED };
const Biome = enum { NONE, FOREST, ICE, DESERT, LAVA };
const Direction = enum { NORTH, SOUTH, EAST, WEST };

pub const Cell = struct {
    kind: CellType,
    biome: Biome,
};

pub const Maze = struct {
    width: u16,
    height: u16,
    cells: []Cell,
    allocator: std.mem.Allocator,
    wall_height: f32 = 16,
    cell_size: f32 = 5,

    pub fn init(allocator: std.mem.Allocator, width: u16, height: u16) !Maze {
        const cells = try allocator.alloc(Cell, width * height);
        for (cells) |*cell| {
            cell.kind = CellType.WALL;
            cell.biome = Biome.NONE;
        }

        return Maze{
            .width = width,
            .height = height,
            .cells = cells,
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *Maze) void {
        self.allocator.free(self.cells);
    }

    pub fn getCell(self: *const Maze, x: u16, y: u16) !Cell {
        if (x >= self.width or y >= self.height) return error.UnreachableCoords;
        return self.cells[y * self.width + x];
    }

    pub fn setCell(self: *const Maze, x: u16, y: u16, cell: Cell) !void {
        if (x >= self.width or y >= self.height) return error.UnreachableCoords;
        self.cells[y * self.width + x] = cell;
    }

    pub fn recursiveBacktracking(self: *Maze, seed: u64, allocator: std.mem.Allocator) !void {
        const Point = struct { x: u16, y: u16 };

        var stack = std.ArrayList(Point){
            .items = &.{},
            .capacity = 0,
        };

        const start_x = self.width / 2;
        const start_y = self.height / 2;

        try self.setCell(start_x, start_y, .{ .kind = CellType.FLOOR, .biome = Biome.NONE });
        try stack.append(allocator, .{ .x = start_x, .y = start_y });

        var prng = std.Random.DefaultPrng.init(seed);
        const rdm = prng.random();

        while (stack.items.len > 0) {
            const current = stack.items[stack.items.len - 1];

            var neighbors: [4]Direction = undefined;
            var neighbors_count: usize = 0;

            if (current.y >= 2) {
                const north = try self.getCell(current.x, current.y - 2);
                if (north.kind == CellType.WALL) {
                    neighbors[neighbors_count] = Direction.NORTH;
                    neighbors_count += 1;
                }
            }
            if (current.y + 2 < self.height) {
                const south = try self.getCell(current.x, current.y + 2);
                if (south.kind == CellType.WALL) {
                    neighbors[neighbors_count] = Direction.SOUTH;
                    neighbors_count += 1;
                }
            }
            if (current.x + 2 < self.width) {
                const east = try self.getCell(current.x + 2, current.y);
                if (east.kind == CellType.WALL) {
                    neighbors[neighbors_count] = Direction.EAST;
                    neighbors_count += 1;
                }
            }
            if (current.x >= 2) {
                const west = try self.getCell(current.x - 2, current.y);
                if (west.kind == CellType.WALL) {
                    neighbors[neighbors_count] = Direction.WEST;
                    neighbors_count += 1;
                }
            }

            if (neighbors_count > 0) {
                const dir = neighbors[rdm.intRangeAtMost(usize, 0, neighbors_count - 1)];

                var next_x = current.x;
                var next_y = current.y;

                switch (dir) {
                    .NORTH => {
                        try self.setCell(current.x, current.y - 1, .{ .kind = CellType.FLOOR, .biome = Biome.NONE });
                        next_y = current.y - 2;
                    },
                    .SOUTH => {
                        try self.setCell(current.x, current.y + 1, .{ .kind = CellType.FLOOR, .biome = Biome.NONE });
                        next_y = current.y + 2;
                    },
                    .EAST => {
                        try self.setCell(current.x + 1, current.y, .{ .kind = CellType.FLOOR, .biome = Biome.NONE });
                        next_x = current.x + 2;
                    },
                    .WEST => {
                        try self.setCell(current.x - 1, current.y, .{ .kind = CellType.FLOOR, .biome = Biome.NONE });
                        next_x = current.x - 2;
                    },
                }

                try self.setCell(next_x, next_y, .{ .kind = CellType.FLOOR, .biome = Biome.NONE });
                try stack.append(allocator, .{ .x = next_x, .y = next_y });
            } else {
                _ = stack.pop();
            }
        }
    }

    pub fn randomWalkDeform(self: *Maze, seed: u64, steps: usize) !void {
        var prng = std.Random.DefaultPrng.init(seed);
        const rdm = prng.random();

        var x: u16 = rdm.intRangeAtMost(u16, 1, self.width - 2);
        var y: u16 = rdm.intRangeAtMost(u16, 1, self.height - 2);

        var dir: i8 = rdm.intRangeAtMost(i8, 0, 3);

        for (0..steps) |_| {
            try self.setCell(x, y, .{ .kind = CellType.FLOOR, .biome = Biome.NONE });

            if (rdm.float(f32) < 0.1) dir = rdm.intRangeAtMost(i8, 0, 3);

            switch (dir) {
                0 => {
                    if (y > 1) y -= 1;
                },
                1 => {
                    if (y < self.height - 2) y += 1;
                },
                2 => {
                    if (x < self.width - 2) x += 1;
                },
                3 => {
                    if (x > 1) x -= 1;
                },
                else => {},
            }
        }
    }

    pub fn caveSmooth(self: *Maze, iterations: usize) !void {
        const temp = try self.allocator.alloc(Cell, self.width * self.height);
        defer self.allocator.free(temp);

        for (0..iterations) |_| {
            @memcpy(temp, self.cells);

            var y: usize = 0;
            while (y < self.height) : (y += 1) {
                var x: usize = 0;
                while (x < self.width) : (x += 1) {
                    const x_u16: u16 = @intCast(x);
                    const y_u16: u16 = @intCast(y);
                    const wall_neighbors = self.countWallNeighbors(temp, x_u16, y_u16);

                    if (wall_neighbors > 4) {
                        self.cells[y * self.width + x].kind = CellType.WALL;
                    } else if (wall_neighbors < 4) {
                        self.cells[y * self.width + x].kind = CellType.FLOOR;
                    }
                }
            }
        }
    }

    fn countWallNeighbors(self: *const Maze, data: []const Cell, x: u16, y: u16) usize {
        var count: usize = 0;

        var ny_off: i16 = -1;
        while (ny_off <= 1) : (ny_off += 1) {
            var nx_off: i16 = -1;
            while (nx_off <= 1) : (nx_off += 1) {
                if (nx_off == 0 and ny_off == 0) continue;

                const nx = @as(i16, @intCast(x)) + nx_off;
                const ny = @as(i16, @intCast(y)) + ny_off;

                if (nx < 0 or ny < 0 or nx >= @as(i16, @intCast(self.width)) or ny >= @as(i16, @intCast(self.height))) {
                    count += 1;
                } else {
                    const idx = @as(usize, @intCast(ny)) * self.width + @as(usize, @intCast(nx));
                    if (data[idx].kind == CellType.WALL) count += 1;
                }
            }
        }

        return count;
    }

    pub fn generateBiomesHybrid(self: *Maze, seed: u64, biome_count: usize) !void {
        const Point = struct { x: u16, y: u16, biome: Biome };

        var prng = std.Random.DefaultPrng.init(seed);
        const rdm = prng.random();

        var centers = try self.allocator.alloc(Point, biome_count);
        defer self.allocator.free(centers);

        const all_biomes = [_]Biome{ .FOREST, .ICE, .DESERT, .LAVA };
        for (0..biome_count) |i| {
            centers[i] = Point{
                .x = rdm.intRangeAtMost(u16, 0, self.width - 1),
                .y = rdm.intRangeAtMost(u16, 0, self.height - 1),
                .biome = all_biomes[i % all_biomes.len],
            };
        }

        var y: usize = 0;
        while (y < self.height) : (y += 1) {
            var x: usize = 0;
            while (x < self.width) : (x += 1) {
                var idx = y * self.width + x;
                const cell = &self.cells[idx];

                var min_dist: f32 = std.math.inf(f32);
                var chosen: Biome = Biome.NONE;

                for (centers) |center| {
                    const x_i32: u16 = @intCast(x);
                    const y_i32: u16 = @intCast(y);
                    const dx = @as(f32, @floatFromInt(@abs((x_i32) - @as(i32, center.x))));
                    const dy = @as(f32, @floatFromInt(@abs((y_i32) - @as(i32, center.y))));
                    const dist = @sqrt(dx * dx + dy * dy);
                    if (dist < min_dist) {
                        min_dist = dist;
                        chosen = center.biome;
                    }
                }

                const noise_val: f32 = @as(f32, (rdm.float(f32) - 0.5) * 0.2);
                if (noise_val > 0.1) {
                    idx = (@intFromEnum(chosen) + 1) % all_biomes.len;
                    chosen = all_biomes[idx];
                }

                cell.biome = chosen;
            }
        }
    }

    pub fn draw(self: *const Maze, player_pos: c.Vector3) !void {
        const render_distance: f32 = 1000.0;

        for (0..self.height) |y| {
            for (0..self.width) |x| {
                const x_u16: u16 = @intCast(x);
                const y_u16: u16 = @intCast(y);
                const cell = try self.getCell(x_u16, y_u16);

                const world_x = @as(f32, @floatFromInt(x_u16)) * self.cell_size;
                const world_z = @as(f32, @floatFromInt(y_u16)) * self.cell_size;

                const dx = world_x - player_pos.x;
                const dz = world_z - player_pos.z;
                const dist = @sqrt(dx * dx + dz * dz);

                if (dist > render_distance) continue;

                const pos = c.Vector3{ .x = world_x, .y = self.wall_height / 2, .z = world_z };

                switch (cell.kind) {
                    CellType.WALL => {
                        const biomeColor = switch (cell.biome) {
                            Biome.FOREST => c.GREEN,
                            Biome.DESERT => c.BEIGE,
                            Biome.LAVA => c.RED,
                            Biome.ICE => c.SKYBLUE,
                            else => c.GRAY,
                        };

                        c.DrawCubeV(pos, .{ .x = self.cell_size, .y = self.wall_height, .z = self.cell_size }, biomeColor);
                        c.DrawCubeWiresV(pos, .{ .x = self.cell_size, .y = self.wall_height, .z = self.cell_size }, c.DARKGRAY);
                    },
                    CellType.FLOOR => {
                        const biomeColor = switch (cell.biome) {
                            Biome.FOREST => c.DARKGREEN,
                            Biome.DESERT => c.DARKBROWN,
                            Biome.LAVA => c.DARKPURPLE,
                            Biome.ICE => c.DARKBLUE,
                            else => c.BLACK,
                        };

                        const floor_pos = c.Vector3{ .x = world_x, .y = 0, .z = world_z };
                        c.DrawPlane(floor_pos, .{ .x = self.cell_size, .y = self.cell_size }, biomeColor);
                    },
                    else => {},
                }
            }
        }
    }
};
