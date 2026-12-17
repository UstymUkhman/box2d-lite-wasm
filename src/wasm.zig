const std = @import("std");
const lib = @import("root.zig");
const Contact = @import("arbiter.zig").Contact;

var world: ?lib.World = null;

fn getWorld() ?*lib.World
{
    return if (world) |*w| w else null;
}

fn getBody(index: u32) ?*lib.Body
{
    if (getWorld()) |w|
    {
        const i: usize = @intCast(index);

        if (i < w.bodies.items.len)
        {
            return w.bodies.items[i];
        }
    }

    return null;
}

fn getContact(index: u32) ?Contact
{
    if (getWorld()) |w|
    {
        var contact: usize = 0;
        var iterator = w.arbiters.iterator();

        while (iterator.next()) |entry|
        {
            const arbiter = entry.value_ptr;
            const end = contact + arbiter.num_contacts;

            if (index < end)
            {
                return arbiter.contacts[index - contact];
            }

            contact = end;
        }
    }

    return null;
}

export fn init(gravity_x: f32, gravity_y: f32, iterations: u32) callconv(.c) void
{
    deinit();
    const gravity = lib.Vec2 { .x = gravity_x, .y = gravity_y };
    world = lib.World.init(std.heap.wasm_allocator, &gravity, @intCast(iterations));
}

export fn addBody(width: f32, height: f32, mass: f32, x: f32, y: f32, rotation: f32, friction: f32) callconv(.c) u32
{
    if (getWorld()) |w|
    {
        var body = lib.Body { .id = w.getBodyId() };
        body.set(&lib.Vec2 { .x = width, .y = height }, mass);

        body.position.set(x, y);
        body.rotation = rotation;
        body.friction = friction;

        _ = w.addBody(&body);
        return @intCast(w.bodies.items.len - 1);
    }

    return 0;
}

export fn addJoint(body_a: u32, body_b: u32, anchor_x: f32, anchor_y: f32) callconv(.c) u32
{
    if (getWorld()) |w|
    {
        var joint = lib.Joint {};
        var anchor = lib.Vec2 { .x = anchor_x, .y = anchor_y };
        joint.set(w.bodies.items[@intCast(body_a)], w.bodies.items[@intCast(body_b)], &anchor);

        w.addJoint(&joint);
        return @intCast(w.joints.items.len - 1);
    }

    return 0;
}

export fn getBodyX(index: u32) callconv(.c) f32
{
    return if (getBody(index)) |body| body.position.x else 0;
}

export fn getBodyY(index: u32) callconv(.c) f32
{
    return if (getBody(index)) |body| body.position.y else 0;
}

export fn getBodyRotation(index: u32) callconv(.c) f32
{
    return if (getBody(index)) |body| body.rotation else 0;
}

export fn getContactX(index: u32) callconv(.c) f32
{
    return if (getContact(index)) |contact| contact.position.x else 0;
}

export fn getContactY(index: u32) callconv(.c) f32
{
    return if (getContact(index)) |contact| contact.position.y else 0;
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