const FeaturePair = @import("arbiter.zig").FeaturePair;
const Contact = @import("arbiter.zig").Contact;
const Vec2 = @import("vec2.zig").Vec2;
const Mat4 = @import("mat4.zig").Mat4;
const Body = @import("body.zig").Body;

const dot = @import("vec2.zig").dot;
const swap = @import("std").mem.swap;
const sign = @import("std").math.sign;
const clamp = @import("std").math.clamp;
const vec2MulFloat = @import("vec2.zig").vec2MulFloat;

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
    edge1,
    edge2,
    edge3,
    edge4
};

const no_edges = FeaturePair
{
    .edge = .{
         .in_edge1 = .none,
        .out_edge1 = .none,
         .in_edge2 = .none,
        .out_edge2 = .none
    }
};

const ClipVertex = struct
{
    pair: FeaturePair = no_edges,
    vec: Vec2 = Vec2 { .x = 0, .y = 0 }
};

fn flip(pair: *FeaturePair) void
{
    swap(Edge, &pair.edge.in_edge1, &pair.edge.in_edge2);
    swap(Edge, &pair.edge.out_edge1, &pair.edge.out_edge2);
}

fn clipSegmentToLine(
    v_out: *[2]ClipVertex,
    v_in: *[2]ClipVertex,
    normal: *const Vec2,
    clip_edge: Edge,
    offset: f32
) usize
{
    const distance0 = dot(normal, &v_in[0].vec) - offset;
    const distance1 = dot(normal, &v_in[1].vec) - offset;

    var num_out: usize = 0;

    if (distance0 <= 0)
    {
        v_out[num_out] = v_in[0];
        num_out += 1;
    }

    if (distance1 <= 0)
    {
        v_out[num_out] = v_in[1];
        num_out += 1;
    }

    if (distance0 * distance1 < 0)
    {
        const interp = distance0 / (distance0 - distance1);
        var v_in_interp = vec2MulFloat(&v_in[1].vec.sub(&v_in[0].vec), interp);
        v_out[num_out].vec.assign(&v_in_interp.add(&v_in[0].vec));

        if (0 < distance0)
        {
            v_out[num_out].pair = v_in[0].pair;
            v_out[num_out].pair.edge.in_edge1 = clip_edge;
	        v_out[num_out].pair.edge.in_edge2 = .none;
        }
        else
        {
            v_out[num_out].pair = v_in[1].pair;
            v_out[num_out].pair.edge.out_edge1 = clip_edge;
            v_out[num_out].pair.edge.out_edge2 = .none;
        }

        num_out += 1;
    }

    return num_out;
}

fn computeIncidentEdge(c: *[2]ClipVertex, h: *const Vec2, pos: *const Vec2, rot: *Mat4, normal: *const Vec2) void
{
    var rot_t = rot.transpose();
    var n = rot_t.mulVec2(normal);

    const n_abs = n.abs();
    n = n.neg();

    if (n_abs.y < n_abs.x)
    {
        if (0 < sign(n.x))
        {
            c[0].vec.set(h.x, -h.y);
            c[0].pair.edge.in_edge2 = .edge3;
            c[0].pair.edge.out_edge2 = .edge4;

            c[1].vec.set(h.x, h.y);
            c[1].pair.edge.in_edge2 = .edge4;
            c[1].pair.edge.out_edge2 = .edge1;
        }
        else
        {
            c[0].vec.set(-h.x, h.y);
            c[0].pair.edge.in_edge2 = .edge1;
            c[0].pair.edge.out_edge2 = .edge2;

            c[1].vec.set(-h.x, -h.y);
            c[1].pair.edge.in_edge2 = .edge2;
            c[1].pair.edge.out_edge2 = .edge3;
        }
    }
    else
    {
        if (0 < sign(n.y))
        {
            c[0].vec.set(h.x, h.y);
            c[0].pair.edge.in_edge2 = .edge4;
            c[0].pair.edge.out_edge2 = .edge1;

            c[1].vec.set(-h.x, h.y);
            c[1].pair.edge.in_edge2 = .edge1;
            c[1].pair.edge.out_edge2 = .edge2;
        }
        else
        {
            c[0].vec.set(-h.x, -h.y);
            c[0].pair.edge.in_edge2 = .edge2;
            c[0].pair.edge.out_edge2 = .edge3;

            c[1].vec.set(h.x, -h.y);
            c[1].pair.edge.in_edge2 = .edge3;
            c[1].pair.edge.out_edge2 = .edge4;
        }
    }

    var rot_v = rot.mulVec2(&c[0].vec);
    c[0].vec.assign(&rot_v.add(pos));

    rot_v = rot.mulVec2(&c[1].vec);
    c[1].vec.assign(&rot_v.add(pos));
}

fn collideCircles(contacts: [*]Contact, body_a: *const Body, body_b: *const Body) usize
{
    var pos_b = body_b.position;
    const radius = body_a.radius + body_b.radius;

    const dp = pos_b.sub(&body_a.position);
    const dist_sq = dot(&dp, &dp);

    if (radius * radius < dist_sq)
    {
        return 0;
    }

    var dist: f32 = 0;
    var normal = Vec2 { .x = 1, .y = 0 };

    if (1e-12 < dist_sq)
    {
        dist = @sqrt(dist_sq);
        normal = vec2MulFloat(&dp, 1 / dist);
    }

    const separation = dist - radius;
    const offset = body_a.radius + separation * 0.5;

    contacts[0].pair = no_edges;
    contacts[0].normal = normal;
    contacts[0].separation = separation;
    contacts[0].position = Vec2 {
        .x = body_a.position.x + normal.x * offset,
        .y = body_a.position.y + normal.y * offset
    };

    return 1;
}

fn collideBoxCircle(contacts: [*]Contact, box: *const Body, circle: *const Body) usize
{
    var rot = Mat4 {};
    rot.fromAng(box.rotation);
    var rot_t = rot.transpose();

    var circle_pos = circle.position;
    const h = vec2MulFloat(&box.width, 0.5);
    var c = rot_t.mulVec2(&circle_pos.sub(&box.position));
    const local = Vec2 { .x = clamp(c.x, -h.x, h.x), .y = clamp(c.y, -h.y, h.y) };

    var separation: f32 = undefined;
    var local_normal = c.sub(&local);
    var local_contact: Vec2 = undefined;
    const dist_sq = dot(&local_normal, &local_normal);

    if (0 < dist_sq)
    {
        const dist = @sqrt(dist_sq);

        if (circle.radius < dist)
        {
            return 0;
        }

        local_normal = vec2MulFloat(&local_normal, 1 / dist);
        separation = dist - circle.radius;
        local_contact = local;
    }
    else
    {
        const dx = h.x - @abs(c.x);
        const dy = h.y - @abs(c.y);

        if (dx < dy)
        {
            separation = -(dx + circle.radius);
            const s: f32 = if (c.x < 0) -1 else 1;
            local_normal = Vec2 { .x = s, .y = 0 };
            local_contact = Vec2 { .x = h.x * s, .y = c.y };
        }
        else
        {
            separation = -(dy + circle.radius);
            const s: f32 = if (c.y < 0) -1 else 1;
            local_normal = Vec2 { .x = 0, .y = s };
            local_contact = Vec2 { .x = c.x, .y = h.y * s };
        }
    }

    var box_pos = box.position;
    const normal = rot.mulVec2(&local_normal);
    const contact = rot.mulVec2(&local_contact);

    contacts[0].pair = no_edges;
    contacts[0].normal = normal;
    contacts[0].separation = separation;
    contacts[0].position = box_pos.add(&contact);

    return 1;
}

fn collideBoxes(contacts: [*]Contact, body_a: *const Body, body_b: *const Body) usize
{
    const h_a = vec2MulFloat(&body_a.width, 0.5);
    const h_b = vec2MulFloat(&body_b.width, 0.5);

    var pos_a = body_a.position;
    var pos_b = body_b.position;

    var rot_a = Mat4 {};
    rot_a.fromAng(body_a.rotation);

    var rot_b = Mat4 {};
    rot_b.fromAng(body_b.rotation);

    var rot_a_t = rot_a.transpose();
    var rot_b_t = rot_b.transpose();

    const dp = pos_b.sub(&pos_a);
    var d_a = rot_a_t.mulVec2(&dp);
    var d_b = rot_b_t.mulVec2(&dp);

    var c = rot_a_t.mul(&rot_b);
    var abs_c = c.abs();
    var abs_c_t = abs_c.transpose();

    var face_a = d_a.abs();
    face_a.subAssign(&h_a);
    face_a.subAssign(&abs_c.mulVec2(&h_b));

    if (0 < face_a.x or face_a.y > 0)
    {
        return 0;
    }

    var face_b = d_b.abs();
    face_b.subAssign(&abs_c_t.mulVec2(&h_a));
    face_b.subAssign(&h_b);

    if (0 < face_b.x or face_b.y > 0)
    {
        return 0;
    }

    var axis = Axis.face_a_x;
    var separation = face_a.x;

    const relative_tol = 0.95;
    const absolute_tol = 0.01;

    var normal = if (0 < d_a.x) rot_a.col1 else rot_a.col1.neg();

    if (face_a.y > relative_tol * separation + absolute_tol * h_a.y)
    {
        axis = .face_a_y;
        separation = face_a.y;
        normal = if (0 < d_a.y) rot_a.col2 else rot_a.col2.neg();
    }

    if (face_b.x > relative_tol * separation + absolute_tol * h_b.x)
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
    var front: f32 = undefined;

    var neg_side: f32 = undefined;
    var pos_side: f32 = undefined;

    var neg_edge: Edge = undefined;
    var pos_edge: Edge = undefined;

    var incident_edge: [2]ClipVertex = .{
        .{ .vec = .{}, .pair = no_edges },
        .{ .vec = .{}, .pair = no_edges }
    };

    switch (axis)
    {
        .face_a_x =>
        {
            front_normal = normal;
            side_normal = rot_a.col2;
            front = dot(&pos_a, &front_normal) + h_a.x;

            const side = dot(&pos_a, &side_normal);
            neg_side = -side + h_a.y;
            pos_side = side + h_a.y;

            neg_edge = .edge3;
            pos_edge = .edge1;

            computeIncidentEdge(&incident_edge, &h_b, &pos_b, &rot_b, &front_normal);
        },

        .face_a_y =>
        {
            front_normal = normal;
            side_normal = rot_a.col1;
            front = dot(&pos_a, &front_normal) + h_a.y;

            const side = dot(&pos_a, &side_normal);
            neg_side = -side + h_a.x;
            pos_side = side + h_a.x;

            neg_edge = .edge2;
            pos_edge = .edge4;

            computeIncidentEdge(&incident_edge, &h_b, &pos_b, &rot_b, &front_normal);
        },

        .face_b_x =>
        {
            front_normal = normal.neg();
            side_normal = rot_b.col2;
            front = dot(&pos_b, &front_normal) + h_b.x;

            const side = dot(&pos_b, &side_normal);
            neg_side = -side + h_b.y;
            pos_side = side + h_b.y;

            neg_edge = .edge3;
            pos_edge = .edge1;

            computeIncidentEdge(&incident_edge, &h_a, &pos_a, &rot_a, &front_normal);
        },

        .face_b_y =>
        {
            front_normal = normal.neg();
            side_normal = rot_b.col1;
            front = dot(&pos_b, &front_normal) + h_b.y;

            const side = dot(&pos_b, &side_normal);
            neg_side = -side + h_b.x;
            pos_side = side + h_b.x;

            neg_edge = .edge2;
            pos_edge = .edge4;

            computeIncidentEdge(&incident_edge, &h_a, &pos_a, &rot_a, &front_normal);
        }
    }

    var clip_points1: [2]ClipVertex = .{
        .{ .vec = .{}, .pair = no_edges },
        .{ .vec = .{}, .pair = no_edges }
    };

    var clip_points2: [2]ClipVertex = .{
        .{ .vec = .{}, .pair = no_edges },
        .{ .vec = .{}, .pair = no_edges }
    };

    var np = clipSegmentToLine(&clip_points1, &incident_edge, &side_normal.neg(), neg_edge, neg_side);

    if (np < 2)
    {
        return 0;
    }

    np = clipSegmentToLine(&clip_points2, &clip_points1, &side_normal, pos_edge, pos_side);

    if (np < 2)
    {
        return 0;
    }

    var num_contacts: usize = 0;

    for (0..2) |i|
    {
        const sep = dot(&front_normal, &clip_points2[i].vec) - front;

        if (sep <= 0)
        {
            contacts[num_contacts].normal = normal;
            contacts[num_contacts].separation = sep;
            contacts[num_contacts].pair = clip_points2[i].pair;
            contacts[num_contacts].position = clip_points2[i].vec.sub(&vec2MulFloat(&front_normal, sep));

            if (axis == .face_b_x or axis == .face_b_y)
            {
                flip(&contacts[num_contacts].pair);
            }

            num_contacts += 1;
        }
    }

    return num_contacts;
}

pub fn collide(contacts: [*]Contact, body_a: *const Body, body_b: *const Body) usize
{
    if (body_a.shape == .box)
    {
        if (body_b.shape == .box)
        {
            return collideBoxes(contacts, body_a, body_b);
        }

        return collideBoxCircle(contacts, body_a, body_b);
    }

    if (body_b.shape == .box)
    {
        const num_contacts = collideBoxCircle(contacts, body_b, body_a);

        if (0 < num_contacts)
        {
            contacts[0].normal = contacts[0].normal.neg();
        }

        return num_contacts;
    }

    return collideCircles(contacts, body_a, body_b);
}