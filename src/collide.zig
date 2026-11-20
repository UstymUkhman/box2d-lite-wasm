const FeaturePair = @import("arbiter.zig").FeaturePair;
const vec2MulFloat = @import("vec2.zig").vec2MulFloat;
const Contact = @import("arbiter.zig").Contact;
const Vec2 = @import("vec2.zig").Vec2;
const Mat4 = @import("mat4.zig").Mat4;
const Body = @import("body.zig").Body;
const dot = @import("vec2.zig").dot;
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

inline fn absMat4(mat: *const Mat4) Mat4
{
    var col1 = mat.col1; var col2 = mat.col2;
    return Mat4 { .col1 = col1.abs(), .col2 = col2.abs() };
}

inline fn mulMat4(a: *Mat4, b: *const Mat4) Mat4
{
    var mat = Mat4 {};

    const col1 = a.mulVec2(&b.col1);
    const col2 = a.mulVec2(&b.col2);

    mat.col1.set(col1.x, col1.y);
    mat.col2.set(col2.x, col2.y);

    return mat;
}

fn clip_segment_to_line(
    v_out: *[2]ClipVertex,
    v_in: *[2]ClipVertex,
    normal: *const Vec2,
    offset: f32,
    clip_edge: Edge
) usize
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

pub fn collide(contacts: [*]Contact, body_a: *const Body, body_b: *const Body) usize
{
    const h_a = vec2MulFloat(&body_a.width, 0.5);
    const h_b = vec2MulFloat(&body_b.width, 0.5);

    var pos_a = body_a.position;
    var pos_b = body_b.position;

    var rot_a = Mat4 {};
    rot_a.fromAngle(body_a.rotation);

    var rot_b = Mat4 {};
    rot_b.fromAngle(body_b.rotation);

    var rot_a_t = rot_a.transpose();
    var rot_b_t = rot_b.transpose();

    const dp = pos_b.sub(&pos_a);
    var d_a = rot_a_t.mulVec2(&dp);
    var d_b = rot_b_t.mulVec2(&dp);

    const c = mulMat4(&rot_a_t, &rot_b);
    var abs_c = absMat4(&c);
    var abs_c_t = abs_c.transpose();

    var face_a = d_a.abs();
    face_a.subAssign(&h_a);
    face_a.subAssign(&abs_c.mulVec2(&h_b));

    if (0 < face_a.x or face_a.y > 0)
        return 0;

    var face_b = d_b.abs();
    face_b.subAssign(&abs_c_t.mulVec2(&h_a));
    face_b.subAssign(&h_b);

    if (0 < face_b.x or face_b.y > 0)
        return 0;

    var axis = Axis.face_a_x;
    var separation = face_a.x;
    var normal = if (0 < d_a.x) rot_a.col1 else rot_a.col1.neg();

    const relative_tol = 0.95;
	const absolute_tol = 0.01;

    if (face_a.y > relative_tol * separation + absolute_tol * h_a.y)
    {
        axis = .face_a_y;
        separation = face_a.y;
        normal = if (0 < d_a.y) rot_a.col2 else rot_a.col2.neg();
    }

    if (face_b.x > relative_tol * separation + absolute_tol + h_b.x)
    {
        axis = .face_b_x;
        separation = face_b.x;
        normal = if (0 < d_b.x) rot_b.col1 else rot_b.col1.neg();
    }

    if (face_b.y > relative_tol * separation + absolute_tol * h_b.y)
    {
        axis = .face_b_y;
        separation = face_b.y;
        normal = if (0 < d_b.y) rot_b.col2 else rot_b.col2.neg();
    }

    var front_normal: Vec2 = undefined;
    var side_normal: Vec2 = undefined;

    var incident_edge: [2]ClipVertex =
    .{
        .{ .v = .{}, .fp = no_edges },
        .{ .v = .{}, .fp = no_edges }
    };

    var front: f32 = undefined;
    var neg_side: f32 = undefined;
    var pos_side: f32 = undefined;
    var neg_edge: Edge = undefined;
    var pos_edge: Edge = undefined;

    switch (axis)
    {
        .face_a_x =>
        {
            front_normal = normal;
            front = dot(&pos_a, &front_normal) + h_a.x;
            side_normal = rot_a.col2;
            const side = dot(&pos_a, &side_normal);
            neg_side = -side + h_a.y;
            pos_side = side + h_a.y;
            neg_edge = .edge_3;
            pos_edge = .edge_1;
            compute_incident_edge(&incident_edge, &h_b, &pos_b, &rot_b, &front_normal);
        },

        .face_a_y =>
        {
            front_normal = normal;
            front = dot(&pos_a, &front_normal) + h_a.y;
            side_normal = rot_a.col1;
            const side = dot(&pos_a, &side_normal);
            neg_side = -side + h_a.x;
            pos_side = side + h_a.x;
            neg_edge = .edge_2;
            pos_edge = .edge_4;
            compute_incident_edge(&incident_edge, &h_b, &pos_b, &rot_b, &front_normal);
        },

        .face_b_x =>
        {
            front_normal = normal.neg();
            front = dot(&pos_b, &front_normal) + h_b.x;
            side_normal = rot_b.col2;
            const side = dot(&pos_b, &side_normal);
            neg_side = -side + h_b.y;
            pos_side = side + h_b.y;
            neg_edge = .edge_3;
            pos_edge = .edge_1;
            compute_incident_edge(&incident_edge, &h_a, &pos_a, &rot_a, &front_normal);
        },

        .face_b_y =>
        {
            front_normal = normal.neg();
            front = dot(&pos_b, &front_normal) + h_b.y;
            side_normal = rot_b.col1;
            const side = dot(&pos_b, &side_normal);
            neg_side = -side + h_b.x;
            pos_side = side + h_b.x;
            neg_edge = .edge_2;
            pos_edge = .edge_4;
            compute_incident_edge(&incident_edge, &h_a, &pos_a, &rot_a, &front_normal);
        }
    }

    var clip_points1: [2]ClipVertex =
    .{
        .{ .v = .{}, .fp = no_edges },
        .{ .v = .{}, .fp = no_edges }
    };

    var clip_points2: [2]ClipVertex =
    .{
        .{ .v = .{}, .fp = no_edges },
        .{ .v = .{}, .fp = no_edges }
    };

    var np = clip_segment_to_line(&clip_points1, &incident_edge, &side_normal.neg(), neg_side, neg_edge);

    if (np < 2) return 0;

    np = clip_segment_to_line(&clip_points2, &clip_points1, &side_normal, pos_side, pos_edge);

    if (np < 2) return 0;

    var num_contacts: usize = 0;

    for (0..2) |i|
    {
        const sep = dot(&front_normal, &clip_points2[i].v) - front;

        if (sep <= 0)
        {
            contacts[num_contacts].separation = sep;
			contacts[num_contacts].normal = normal;

            contacts[num_contacts].position = clip_points2[i].v.sub(&vec2MulFloat(&front_normal, sep));
			contacts[num_contacts].feature = clip_points2[i].fp;

            if (axis == .face_b_x or axis == .face_b_y)
                flip(&contacts[num_contacts].feature);

            num_contacts += 1;
        }
    }

    return num_contacts;
}