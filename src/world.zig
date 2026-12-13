const std = @import("std");
const Vec2 = @import("vec2.zig").Vec2;
const Body = @import("body.zig").Body;
const Joint = @import("joint.zig").Joint;
const Arbiter = @import("arbiter.zig").Arbiter;
const ArbiterKey = @import("arbiter.zig").ArbiterKey;
const vec2MulFloat = @import("vec2.zig").vec2MulFloat;

pub const World = struct
{
    gravity: Vec2,
    body_id: u64 = 0,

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
        return World {
            .arbiters = std.AutoHashMap(ArbiterKey, Arbiter).init(alloc),
            .gravity = Vec2 { .x = gravity.x, .y = gravity.y },
            .iterations = iterations,
            .alloc = alloc
        };
    }

    pub fn getBodyId(this: *World) u64
    {
        const id = this.body_id;
        this.body_id += 1;
        return id;
    }

    pub fn addBody(this: *World, body: *const Body) void
    {
        this.bodies.append(this.alloc, body.*) catch unreachable;
    }

    pub fn addJoint(this: *World, joint: *const Joint) void
    {
        this.joints.append(this.alloc, joint.*) catch unreachable;
    }

    fn broadPhase(this: *World) void
    {
        for (this.bodies.items, 0..) |*bi, i|
        {
            for (this.bodies.items[i + 1..]) |*bj|
            {
                if (bi.*.inv_mass == 0 and bj.*.inv_mass == 0)
                {
                    continue;
                }

                var new_arb = Arbiter.init(bi, bj);
                const key = ArbiterKey.init(bi, bj);

                if (0 < new_arb.num_contacts)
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
        const inv_dt = if (0 < dt) 1 / dt else 0;

        this.broadPhase();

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

        while (iterator.next()) |arbiter|
        {
            arbiter.value_ptr.preStep(inv_dt);
        }

        for (this.joints.items) |*joint|
        {
            joint.preStep(inv_dt);
        }

        for (0..this.iterations) |_|
        {
            iterator = this.arbiters.iterator();

            while (iterator.next()) |arbiter|
            {
                arbiter.value_ptr.applyImpulse();
            }

            for (this.joints.items) |*joint|
            {
                joint.applyImpulse();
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

    pub fn clear(this: *World) void
    {
        this.bodies.clearAndFree(this.alloc);
        this.bodies.deinit(this.alloc);
        this.bodies = std.ArrayList(Body).empty;

        this.joints.clearAndFree(this.alloc);
        this.joints.deinit(this.alloc);
        this.joints = std.ArrayList(Joint).empty;

        this.arbiters.clearAndFree();
        this.arbiters.deinit();
        this.arbiters = std.AutoHashMap(ArbiterKey, Arbiter).init(this.alloc);
    }
};