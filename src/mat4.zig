const Vec2 = @import("vec2.zig").Vec2;
const std = @import("std");

pub const Mat4 = struct
{
    col1: Vec2 = Vec2 {},
    col2: Vec2 = Vec2 {},

    pub fn fromAng(this: *Mat4, angle: f32) void
    {
        const cos = @cos(angle);
        const sin = @sin(angle);

        this.col1.x =  cos;
        this.col1.y =  sin;

        this.col2.x = -sin;
        this.col2.y =  cos;
    }

    fn fromVec(this: *Mat4, col1: *const Vec2, col2: *const Vec2) void
    {
        this.col1.set(col1.x, col1.y);
        this.col2.set(col2.x, col2.y);
    }

    pub fn mul(this: *Mat4, multiplier: *const Mat4) Mat4
    {
        var mat = Mat4 {};

        const col1 = this.mulVec2(&multiplier.col1);
        const col2 = this.mulVec2(&multiplier.col2);

        mat.col1.set(col1.x, col1.y);
        mat.col2.set(col2.x, col2.y);

        return mat;
    }

    pub fn mulVec2(this: *Mat4, vec: *const Vec2) Vec2
    {
        return Vec2 {
            .x = this.col1.x * vec.x + this.col2.x * vec.y,
            .y = this.col1.y * vec.x + this.col2.y * vec.y
        };
    }

    pub fn add(this: *Mat4, addend: *const Mat4) Mat4
    {
        var mat = Mat4 {};

        const col1 = this.col1.add(&addend.col1);
        const col2 = this.col2.add(&addend.col2);

        mat.fromVec(&col1, &col2);
        return mat;
    }

    pub fn transpose(this: *Mat4) Mat4
    {
        var mat = Mat4 {};

        const col1 = Vec2 { .x = this.col1.x, .y = this.col2.x };
        const col2 = Vec2 { .x = this.col1.y, .y = this.col2.y };

        mat.fromVec(&col1, &col2);
        return mat;
    }

    pub fn invert(this: *Mat4) Mat4
    {
        const a = this.col1.x;
        const b = this.col2.x;
        const c = this.col1.y;
        const d = this.col2.y;

        var mat = Mat4 {};
        var det = a * d - b * c;
        std.debug.assert(det != 0.0);
        det = 1.0 / det;

        mat.col1.x =  det * d;
		mat.col1.y = -det * c;
        mat.col2.x = -det * b;
        mat.col2.y =  det * a;

        return mat;
    }

    pub fn abs(this: *Mat4) Mat4
    {
        var col1 = this.col1;
        var col2 = this.col2;

        return Mat4 {
            .col1 = col1.abs(),
            .col2 = col2.abs()
        };
    }
};