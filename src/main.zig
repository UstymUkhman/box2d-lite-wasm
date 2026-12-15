const std = @import("std");

pub fn main(init: std.process.Init) !void
{
    var child = try std.process.spawn(init.io, .{
        .argv = &.{ "zig", "build", "run" }
    });

    _ = try child.wait(init.io);
}