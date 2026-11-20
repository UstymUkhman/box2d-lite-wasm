const vec2MulFloat = @import("./root.zig").vec.vec2MulFloat;
const ArbiterKey = @import("arbiter.zig").ArbiterKey;
const Arbiter = @import("arbiter.zig").Arbiter;
const Vec2 = @import("./root.zig").vec.Vec2;
const Joint = @import("joint.zig").Joint;
const Body = @import("body.zig").Body;
const std = @import("std");

pub const World = struct
{
    gravity: Vec2,
    iterations: usize,
    alloc: std.mem.Allocator,

    bodies: std.ArrayList(Body) = .empty,
    joints: std.ArrayList(Joint) = .empty,
    arbiters: std.AutoHashMap(ArbiterKey, Arbiter),

    pub const accumulate_impulses: bool = true;
    pub const position_correction: bool = true;
    pub const warm_starting      : bool = true;

    pub fn init(alloc: std.mem.Allocator, gravity: *const Vec2, iterations: usize) @This()
    {
        const arbiters = std.AutoHashMap(ArbiterKey, Arbiter).init(alloc);

        const this = World {
            .gravity = Vec2 { .x = gravity.x, .y = gravity.y },
            .iterations = iterations,
            .arbiters = arbiters,
            .alloc = alloc
        };

        return this;
    }

    pub fn add_joint(this: *World, joint: *const Joint) void
    {
        this.joints.append(this.alloc, joint.*) catch unreachable;
    }

    pub fn add_body(this: *World, body: *const Body) void
    {
        this.bodies.append(this.alloc, body.*) catch unreachable;
    }

    pub fn clear(this: *World) void
    {
        this.joints.clearAndFree(this.alloc);
        this.bodies.clearAndFree(this.alloc);

        this.joints.deinit(this.alloc);
        this.bodies.deinit(this.alloc);

        this.arbiters.clearAndFree();
        this.arbiters.deinit();

        this.bodies = std.ArrayList(Body).empty;
        this.joints = std.ArrayList(Joint).empty;
        this.arbiters = std.AutoHashMap(ArbiterKey, Arbiter).init(this.alloc);
    }

    fn broad_phase(this: *World) void
    {
        for (this.bodies.items) |*bi|
        {
            for (this.bodies.items) |*bj|
            {
                if (bi.*.inv_mass == 0 and bj.*.inv_mass == 0)
                {
                    continue;
                }

                const key = ArbiterKey.init(bi, bj);
                var new_arb = Arbiter.init(bi, bj);

                if (new_arb.num_contacts > 0)
                {
                    var iter = this.arbiters.get(key);

                    if (iter == null)
                    {
                        this.arbiters.put(key, new_arb) catch unreachable;
                    }
                    else
                    {
                        iter.?.update(&new_arb.contacts, new_arb.num_contacts);
                    }
                }
                else
                {
                    _ = this.arbiters.remove(key);
                }
            }
        }
    }

    pub fn step(this: *World, dt: f32) void
    {
        this.broad_phase();

        for (this.bodies.items) |*body|
        {
            if (body.inv_mass == 0)
            {
                continue;
            }

            body.velocity.addAssign(&vec2MulFloat(&this.gravity.add(&vec2MulFloat(&body.force, body.inv_mass)), dt));
            body.angular_velocity += body.torque * body.inv_i * dt;
        }

        var iterator = this.arbiters.iterator();
        const inv_dt = if (0 < dt) 1 / dt else 0;

        while (iterator.next()) |arbiter|
        {
            arbiter.value_ptr.pre_step(inv_dt);
        }

        for (this.joints.items) |*joint|
        {
            joint.pre_step(inv_dt);
        }

        for (0..this.iterations) |_|
        {
            iterator = this.arbiters.iterator();

            while (iterator.next()) |arbiter|
            {
                arbiter.value_ptr.apply_impulse();
            }

            for (this.joints.items) |*joint|
            {
                joint.apply_impulse();
            }
        }

        for (this.bodies.items) |*body|
        {
            body.position.addAssign(&vec2MulFloat(&body.velocity, dt));
            body.rotation += body.angular_velocity * dt;

            body.force.set(0, 0);
            body.torque = 0;
        }
    }
};