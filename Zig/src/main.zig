const std = @import("std");
const lib = @import("root.zig");

const Demo = struct
{
    index: usize = 0,

    num_bodies: usize = 0,
    num_joints: usize = 0,

    iterations: usize = 10,
    time_stamp: f32 = 1 / 60,
    alloc: std.mem.Allocator,

    bomb: ?*lib.body.Body = undefined,
    gravity: lib.vec.Vec2 = .{ .x = 0, .y = -10 },

    bodies: std.ArrayList(lib.body.Body) = .empty,
    joints: std.ArrayList(lib.joint.Joint) = .empty
};

const DemoFn = *const fn (*lib.world.World, *Demo)
    @typeInfo(@typeInfo(@TypeOf(demo1)).@"fn".return_type.?).error_union.error_set!void;

fn init_demo(world: *lib.world.World, demo: *Demo, demos: *const [1]DemoFn, index: usize) !void
{
    world.clear();

    demo.num_bodies = 0;
    demo.num_joints = 0;
    demo.bomb = null;

	demo.index = index;
	try demos[index](world, demo);
}

fn demo1(world: *lib.world.World, demo: *Demo) !void
{
    var ground = lib.body.Body { .id = 0 };
    ground.set(&lib.vec.Vec2 { .x = 100, .y = 20 }, std.math.floatMax(f32));
    ground.position.set(0, ground.width.y * -0.5);

    // demo.bodies.append(demo.alloc, ground) catch unreachable;
    try world.add_body(&ground);
    demo.num_bodies += 1;

    var body = lib.body.Body { .id = 1 };
    body.set(&lib.vec.Vec2 { .x = 1, .y = 1 }, 200);
    body.position.set(0, 4);

    // demo.bodies.append(demo.alloc, body) catch unreachable;
    try world.add_body(&body);
    demo.num_bodies += 1;
}

pub fn main(init: std.process.Init) !void
{
    const time_step = 0;
    var demo: Demo = Demo { .alloc = init.gpa };

    var world = lib.world.World.init(init.gpa, &demo.gravity, demo.iterations);

    const demos = [_]DemoFn { demo1 };

    try init_demo(&world, &demo, &demos, 0);

    // while (true)
    // {
        world.step(time_step);

		// for (0..num_bodies) |b|
		// {
		//     draw_body(bodies + b);
		// }
		//
		// for (0..num_joints) |j|
		// {
		//     draw_joint(joints + i);
		// }
		//
        var iterator = world.arbiters.iterator();

        while (iterator.next()) |arbiter|
        {
            for (0..arbiter.value_ptr.*.num_contacts) |c|
            {
                const p = arbiter.value_ptr.*.contacts[c].position;
                std.debug.print("{{ .x = {}, .y = {} }}\n", .{ p.x, p.y });
            }
        }
    // }

    world.clear();
}
