const std = @import("std");
const lib = @import("root.zig");

var world: ?lib.World = null;

fn getWorld() ?*lib.World
{
    return if (world) |*w| w else null;
}

export fn init(gx: f32, gy: f32, i: u32) callconv(.c) void
{
    deinit();
    const gravity = lib.Vec2 { .x = gx, .y = gy };
    world = lib.World.init(std.heap.wasm_allocator, &gravity, @intCast(i));
}

export fn step(dt: f32) callconv(.c) void
{
    if (getWorld()) |w|
    {
        w.step(dt);
    }
}

export fn reset() callconv(.c) void
{
    if (getWorld()) |w|
    {
        w.clear();
        world = lib.World.init(std.heap.wasm_allocator, &w.gravity, w.iterations);
    }
}

export fn deinit() callconv(.c) void
{
    if (getWorld()) |w|
    {
        w.clear();
        world = null;
    }
}