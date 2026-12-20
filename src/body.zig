const std = @import("std");
const Vec2 = @import("vec2.zig").Vec2;

pub const Shape = enum(u8) { box, circle };

pub const Body = struct
{
    id: u64,
    radius: f32 = 0,
    shape: Shape = .box,

    inv_i: f32 = 0,
    i: f32 = std.math.floatMax(f32),

    inv_mass: f32 = 0,
    mass: f32 = std.math.floatMax(f32),

    friction: f32 = 0.2,
    width: Vec2 = Vec2 { .x = 1, .y = 1 },

    torque: f32 = 0,
    force: Vec2 = Vec2 { .x = 0, .y = 0 },

    rotation: f32 = 0,
    position: Vec2 = Vec2 { .x = 0, .y = 0 },

    angular_velocity: f32 = 0,
    velocity: Vec2 = Vec2 { .x = 0, .y = 0 },

    fn set(this: *Body, mass: f32, i: f32) void
    {
        this.mass = mass;
        this.friction = 0.2;

        this.torque = 0;
        this.force.set(0, 0);

        this.rotation = 0;
        this.position.set(0, 0);

        this.angular_velocity = 0;
        this.velocity.set(0, 0);

        if (mass < std.math.floatMax(f32))
        {
            this.i = i;
            this.inv_i = 1 / this.i;
            this.inv_mass = 1 / mass;
        }
        else
        {
            this.i = std.math.floatMax(f32);
            this.inv_i = 0;
            this.inv_mass = 0;
        }
    }

    pub fn setBox(this: *Body, width: *const Vec2, mass: f32) void
    {
        this.shape = .box;
        this.width.assign(width);
        this.set(mass, mass * (width.x * width.x + width.y * width.y) / 12);
    }

    pub fn setCircle(this: *Body, radius: f32, mass: f32) void
    {
        this.shape = .circle;
        this.radius = radius;

        const i = if (mass < std.math.floatMax(f32))
            mass * radius * radius * 0.5
        else
            0;

        this.set(mass, i);
    }

    pub fn addForce(this: *Body, force: *const Vec2) void
    {
        this.force.addAssign(force);
    }

    pub fn getRadius(this: *Body) f32
    {
        return if (this.shape == .box)
            @sqrt(this.width.x * this.width.x + this.width.y * this.width.y) * 0.5
        else
            this.radius;
    }
};