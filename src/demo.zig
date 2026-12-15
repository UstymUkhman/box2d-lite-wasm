const std = @import("std");
const glad = @import("glad");
const glfw = @import("glfw");
const lib = @import("root.zig");
const imgui = @import("imgui_shim");

var window: ?*glfw.GLFWwindow = null;

var width : c_int = 1280;
var height: c_int = 720;

var zoom: f32 = 10.0;
var pan : f32 = 8.0;

const Demo = struct
{
    iterations: usize = 10,
    time_step: f32 = 1.0 / 60.0,
    gravity: lib.vec.Vec2 = .{ .x = 0, .y = -10 }
};

const DemoFn = *const fn (*lib.world.World) void;

fn initDemo(world: *lib.world.World, demos: *const [1]DemoFn, index: usize) void
{
    world.clear();
	demos[index](world);
}

fn demo1(world: *lib.world.World) void
{
    var ground = lib.body.Body { .id = world.getBodyId() };
    ground.set(&lib.vec.Vec2 { .x = 100, .y = 20 }, std.math.floatMax(f32));
    ground.position.set(0, ground.width.y * -0.5);
    world.addBody(&ground);

    var body = lib.body.Body { .id = world.getBodyId() };
    body.set(&lib.vec.Vec2 { .x = 1, .y = 1 }, 200);
    body.position.set(0, 4);
    world.addBody(&body);
}

fn drawBody(body: *const lib.body.Body) void
{
    var r = lib.mat.Mat4 {};
    r.fromAng(body.rotation);

    var h = lib.vec.Vec2 {};
    h.assign(&body.width);
    h = lib.vec.vec2MulFloat(&h, 0.5);

    var vert = [_]lib.vec.Vec2 {
        .{ .x = -h.x, .y = -h.y },
        .{ .x =  h.x, .y = -h.y },
        .{ .x =  h.x, .y =  h.y },
        .{ .x = -h.x, .y =  h.y }
    };

    for (&vert) |*v|
    {
        v.* = r.mulVec2(&v.*);
        v.*.addAssign(&body.position);
    }

    if (false) // body == bomb
    {
        glad.glColor3f(0.4, 0.9, 0.4);
    }
    else
    {
        glad.glColor3f(0.8, 0.8, 0.9);
    }

    glad.glBegin(@intCast(glad.GL_LINE_LOOP));

    for (vert) |v|
    {
        glad.glVertex2f(v.x, v.y);
    }

    glad.glEnd();
}

fn drawJoint(joint: *const lib.joint.Joint) void
{
    var r1 = lib.mat.Mat4 {};
    r1.fromAng(joint.body1.rotation);

    var r2 = lib.mat.Mat4 {};
    r2.fromAng(joint.body2.rotation);

    var x1 = joint.body1.position;
    const p1 = x1.add(&r1.mulVec2(&joint.local_anchor1));

    var x2 = joint.body2.position;
    const p2 = x2.add(&r2.mulVec2(&joint.local_anchor2));

    glad.glColor3f(0.5, 0.5, 0.8);
    glad.glBegin(@intCast(glad.GL_LINES));
    glad.glVertex2f(x1.x, x1.y);
    glad.glVertex2f(p1.x, p1.y);
    glad.glVertex2f(x2.x, x2.y);
    glad.glVertex2f(p2.x, p2.y);
    glad.glEnd();
}

fn glfwErrorCallback(code: c_int, description: [*c]const u8) callconv(.c) void
{
    std.debug.print("GLFW error {}: {s}.\n", .{ code, std.mem.span(description) });
}

fn reshape(_: ?*glfw.GLFWwindow, w: c_int, h: c_int) callconv(.c) void
{
    width = w;
    height = @max(h, 1);

    glad.glViewport(0, 0, width, height);
    glad.glMatrixMode(@intCast(glad.GL_PROJECTION));
    glad.glLoadIdentity();

    const aspect = @as(f32, @floatFromInt(width)) / @as(f32, @floatFromInt(height));

    if (width < height)
    {
        glad.glOrtho(-zoom, zoom, -zoom / aspect + pan, zoom / aspect + pan, -1, 1);
    }
    else
    {
        glad.glOrtho(-zoom * aspect, zoom * aspect, -zoom + pan, zoom + pan, -1, 1);
    }
}

fn keyboard(_: ?*glfw.GLFWwindow, key: c_int, _: c_int, action: c_int, _: c_int) callconv(.c) void
{
    if (action != glfw.GLFW_PRESS)
    {
        return;
    }

    switch (key)
    {
        glfw.GLFW_KEY_ESCAPE => glfw.glfwSetWindowShouldClose(window, 1),

        glfw.GLFW_KEY_1...glfw.GLFW_KEY_9 => std.debug.print("initDemo(&world, &demos, {});\n", .{ key - glfw.GLFW_KEY_1 }),

        glfw.GLFW_KEY_A => lib.world.World.accumulate_impulses = !lib.world.World.accumulate_impulses,

        glfw.GLFW_KEY_P => lib.world.World.position_correction = !lib.world.World.position_correction,

        glfw.GLFW_KEY_W => lib.world.World.warm_starting = !lib.world.World.warm_starting,

        glfw.GLFW_KEY_SPACE => std.debug.print("launchBomb();\n", .{}),

        else => {},
    }
}

pub fn main(init: std.process.Init) !void
{
    _ = glfw.glfwSetErrorCallback(glfwErrorCallback);

    if (glfw.glfwInit() == 0)
    {
        std.debug.print("Failed to initialize GLFW.\n", .{});
        return error.GlfwInitFailed;
    }

    defer glfw.glfwTerminate();

    window = glfw.glfwCreateWindow(width, height, "box2d-lite", null, null);

    if (window == null)
    {
        std.debug.print("Failed to open GLFW window.\n", .{});
        return error.WindowCreationFailed;
    }

    defer glfw.glfwDestroyWindow(window);
    glfw.glfwMakeContextCurrent(window);

    if (glad.gladLoadGLLoader(@ptrCast(&glfw.glfwGetProcAddress)) == 0)
    {
        std.debug.print("Failed to load OpenGL.\n", .{});
        return error.OpenGlLoadFailed;
    }

    glfw.glfwSwapInterval(1);
    _ = glfw.glfwSetWindowSizeCallback(window, reshape);
    _ = glfw.glfwSetKeyCallback(window, keyboard);

    var x_scale: f32 = 0;
    var y_scale: f32 = 0;

    glfw.glfwGetWindowContentScale(window, &x_scale, &y_scale);

    if (imgui.uiInit(window, x_scale) == 0)
    {
        std.debug.print("Failed to initialize ImGui.\n", .{});
        return error.ImGuiInitFailed;
    }

    defer imgui.uiShutdown();
    reshape(window, width, height);

    var demo: Demo = Demo {};
    const demos = [_]DemoFn { demo1 };
    var world = lib.world.World.init(init.gpa, &demo.gravity, demo.iterations);

    defer world.clear();
    initDemo(&world, &demos, 0);

    while (glfw.glfwWindowShouldClose(window) == 0)
    {
        glad.glClear(@intCast(glad.GL_COLOR_BUFFER_BIT | glad.GL_DEPTH_BUFFER_BIT));

        imgui.uiNewFrame();
        var buffer: [64]u8 = undefined;

        imgui.uiText(5, 5, "Demo 1: A Single Box");
        imgui.uiText(5, 35, "Keys: 1-9 Demos, Space to Launch the Bomb");

        const impulses = if (lib.world.World.accumulate_impulses) "ON" else "OFF";
        _ = try std.fmt.bufPrint(&buffer, "(A)ccumulation {s}", .{ impulses });
        imgui.uiText(5, 65, &buffer);

        const position = if (lib.world.World.position_correction) "ON" else "OFF";
        _ = try std.fmt.bufPrint(&buffer, "(P)osition Correction {s}", .{ position });
        imgui.uiText(5, 95, &buffer);
        buffer = undefined;

        const starting = if (lib.world.World.warm_starting) "ON" else "OFF";
        _ = try std.fmt.bufPrint(&buffer, "(W)arm Starting {s}", .{ starting });
        imgui.uiText(5, 125, &buffer);

        glad.glMatrixMode(@intCast(glad.GL_MODELVIEW));
        glad.glLoadIdentity();

        world.step(demo.time_step);

        for (world.bodies.items) |*body|
        {
            drawBody(body);
        }

        for (world.joints.items) |*joint|
        {
            drawJoint(joint);
        }

        glad.glPointSize(4);
        glad.glColor3f(1, 0, 0);
        glad.glBegin(@intCast(glad.GL_POINTS));

        var iterator = world.arbiters.iterator();

        while (iterator.next()) |entry|
        {
            const arbiter = entry.value_ptr;

            for (0..arbiter.num_contacts) |contact|
            {
                const point = arbiter.contacts[contact].position;
                glad.glVertex2f(point.x, point.y);
            }
        }

        glad.glEnd();
        glad.glPointSize(1);

        imgui.uiRender();

        glfw.glfwPollEvents();
        glfw.glfwSwapBuffers(window);
    }
}