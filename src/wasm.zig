const std = @import("std");
const lib = @import("root.zig");
const Contact = @import("arbiter.zig").Contact;

var contacts: std.ArrayList(Contact) = .empty;
var world: ?lib.World = null;
var dirty_contacts = false;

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

fn refreshContacts(w: *lib.World) void
{
    if (!dirty_contacts)
    {
        return;
    }

    contacts.clearRetainingCapacity();
    var iterator = w.arbiters.iterator();

    while (iterator.next()) |entry|
    {
        const arbiter = entry.value_ptr;

        contacts.appendSlice(
            std.heap.wasm_allocator,
            arbiter.contacts[0..arbiter.num_contacts]
        ) catch unreachable;
    }

    dirty_contacts = false;
}

fn getContact(index: u32) ?Contact
{
    if (getWorld()) |w|
    {
        refreshContacts(w);
    }

    const i: usize = @intCast(index);

    if (i < contacts.items.len)
    {
        return contacts.items[i];
    }

    return null;
}

export fn init(gravity_x: f32, gravity_y: f32, iterations: u32) callconv(.c) void
{
    deinit();
    dirty_contacts = false;
    const gravity = lib.Vec2 { .x = gravity_x, .y = gravity_y };
    world = lib.World.init(std.heap.wasm_allocator, &gravity, @intCast(iterations));
}

export fn addBox(width: f32, height: f32, mass: f32, x: f32, y: f32, rotation: f32, friction: f32) callconv(.c) u32
{
    if (getWorld()) |w|
    {
        var body = lib.Body { .id = w.getBodyId() };
        body.setBox(&lib.Vec2 { .x = width, .y = height }, mass);

        body.position.set(x, y);
        body.rotation = rotation;
        body.friction = friction;

        _ = w.addBody(&body);
        return @intCast(w.bodies.items.len - 1);
    }

    return 0;
}

export fn addCircle(radius: f32, mass: f32, x: f32, y: f32, rotation: f32, friction: f32) callconv(.c) u32
{
    if (getWorld()) |w|
    {
        var body = lib.Body { .id = w.getBodyId() };
        body.setCircle(radius, mass);

        body.position.set(x, y);
        body.rotation = rotation;
        body.friction = friction;

        _ = w.addBody(&body);
        return @intCast(w.bodies.items.len - 1);
    }

    return 0;
}

export fn setBodyX(index: u32, x: f32) void
{
    if (getBody(index)) |body|
    {
        body.position.x = x;
    }
}

export fn getBodyX(index: u32) callconv(.c) f32
{
    return if (getBody(index)) |body| body.position.x else 0;
}

export fn setBodyY(index: u32, y: f32) void
{
    if (getBody(index)) |body|
    {
        body.position.y = y;
    }
}

export fn getBodyY(index: u32) callconv(.c) f32
{
    return if (getBody(index)) |body| body.position.y else 0;
}

export fn setBodyRotation(index: u32, rotation: f32) void
{
    if (getBody(index)) |body|
    {
        body.rotation = rotation;
    }
}

export fn getBodyRotation(index: u32) callconv(.c) f32
{
    return if (getBody(index)) |body| body.rotation else 0;
}

export fn setBodyVelocity(index: u32, velocity_x: f32, velocity_y: f32) void
{
    if (getBody(index)) |body|
    {
        body.velocity.set(velocity_x, velocity_y);
    }
}

export fn setBodyAngularVelocity(index: u32, angular_velocity: f32) void
{
    if (getBody(index)) |body|
    {
        body.angular_velocity = angular_velocity;
    }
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
        dirty_contacts = true;
    }
}

export fn reset() callconv(.c) void
{
    contacts.clearRetainingCapacity();
    dirty_contacts = false;

    if (getWorld()) |w|
    {
        w.clear();
        world = lib.World.init(std.heap.wasm_allocator, &w.gravity, w.iterations);
    }
}

export fn deinit() callconv(.c) void
{
    contacts.clearAndFree(std.heap.wasm_allocator);
    dirty_contacts = false;
    contacts = .empty;

    if (getWorld()) |w|
    {
        w.clear();
        world = null;
    }
}