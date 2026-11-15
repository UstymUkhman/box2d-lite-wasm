const vec2MulFloat = @import("utils/vec2.zig").vec2MulFloat;
const FeaturePair = @import("arbiter.zig").FeaturePair;
const Contact = @import("arbiter.zig").Contact;
const Mat4 = @import("utils/mat4.zig").Mat4;
const Vec2 = @import("utils/vec2.zig").Vec2;
const dot = @import("utils/vec2.zig").dot;
const Body = @import("body.zig").Body;
const std = @import("std");

const Axis = enum
{
    face_a_x,
    face_a_y,
    face_b_x,
    face_b_y
};

pub const Edge = enum(u8)
{
    none = 0,
    edge_1,
    edge_2,
    edge_3,
    edge_4
};

const no_edges = FeaturePair
{
    .e = .{
         .in_edge_1 = .none,
        .out_edge_1 = .none,
         .in_edge_2 = .none,
        .out_edge_2 = .none
    }
};

const ClipVertex = struct
{
    v: Vec2,
    fp: FeaturePair = no_edges
};

fn flip(fp: *FeaturePair) void
{
    std.mem.swap(Edge, &fp.e.in_edge_1, &fp.e.in_edge_2);
    std.mem.swap(Edge, &fp.e.out_edge_1, &fp.e.out_edge_2);
}

inline fn absVec2(vec: *const Vec2) Vec2
{
    return Vec2 { .x = @abs(vec.x), .y = @abs(vec.y) };
}

inline fn absMat4(mat: *const Mat4) Mat4
{
    var mat4 = Mat4 {};

    const col1 = absVec2(&mat.col1);
    const col2 = absVec2(&mat.col2);

    mat4.fromVectors(&col1, &col2);
    return mat4;
}

fn clip_segment_to_line(v_out: *[2]ClipVertex, v_in: *[2]ClipVertex, normal: *const Vec2, offset: f32, clip_edge: Edge) usize
{
    var num_out : usize = 0;

    const distance_0 = dot(normal, &v_in[0].v) - offset;
    const distance_1 = dot(normal, &v_in[1].v) - offset;

    if (distance_0 <= 0)
    {
        v_out[num_out] = v_in[0];
        num_out += 1;
    }

    if (distance_1 <= 0)
    {
        v_out[num_out] = v_in[1];
        num_out += 1;
    }

    if (distance_0 * distance_1 < 0)
    {
        const interp = distance_0 / (distance_0 - distance_1);
        var v_in_interp = vec2MulFloat(&v_in[1].v.sub(&v_in[0].v), interp);
        v_out[num_out].v.assign(&v_in_interp.add(&v_in[0].v));

        if (0 < distance_0)
        {
            v_out[num_out].fp = v_in[0].fp;
            v_out[num_out].fp.e.in_edge_1 = clip_edge;
			v_out[num_out].fp.e.in_edge_2 = .none;
        }
        else
        {
            v_out[num_out].fp = v_in[1].fp;
            v_out[num_out].fp.e.out_edge_1 = clip_edge;
            v_out[num_out].fp.e.out_edge_2 = .none;
        }

        num_out += 1;
    }

    return num_out;
}

fn compute_incident_edge(c: *[2]ClipVertex, h: *const Vec2, pos: *const Vec2, rot: *Mat4, normal: *const Vec2) void
{
    var rot_t = rot.transpose();
    var n = rot_t.mulVec2(normal);
    n = n.neg();
    const n_abs = n.abs();

    if (n_abs.y < n_abs.x)
    {
        if (0 < std.math.sign(n.x))
        {
            c[0].v.set(h.x, -h.y);
			c[0].fp.e.in_edge_2 = .edge_3;
			c[0].fp.e.out_edge_2 = .edge_4;

            c[1].v.set(h.x, h.y);
			c[1].fp.e.in_edge_2 = .edge_4;
			c[1].fp.e.out_edge_2 = .edge_1;
        }
        else
        {
            c[0].v.set(-h.x, h.y);
			c[0].fp.e.in_edge_2 = .edge_1;
			c[0].fp.e.out_edge_2 = .edge_2;

			c[1].v.set(-h.x, -h.y);
			c[1].fp.e.in_edge_2 = .edge_2;
			c[1].fp.e.out_edge_2 = .edge_3;
        }
    }
    else
    {
        if (0 < std.math.sign(n.y))
        {
            c[0].v.set(h.x, h.y);
			c[0].fp.e.in_edge_2 = .edge_4;
			c[0].fp.e.out_edge_2 = .edge_1;

            c[1].v.set(-h.x, h.y);
			c[1].fp.e.in_edge_2 = .edge_1;
			c[1].fp.e.out_edge_2 = .edge_2;
        }
        else
        {
            c[0].v.set(-h.x, -h.y);
			c[0].fp.e.in_edge_2 = .edge_2;
			c[0].fp.e.out_edge_2 = .edge_3;

			c[1].v.set(h.x, -h.y);
			c[1].fp.e.in_edge_2 = .edge_3;
			c[1].fp.e.out_edge_2 = .edge_4;
        }
    }

    var rot_v = rot.mulVec2(&c[0].v);
    c[0].v.assign(&rot_v.add(pos));
    rot_v = rot.mulVec2(&c[1].v);
    c[1].v.assign(&rot_v.add(pos));
}
