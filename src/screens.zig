const std = @import("std");
const main = @import("main.zig");

const c = @cImport({
    @cInclude("raylib.h");
    @cInclude("raymath.h");
});

// !FIXME: Add error checking
pub fn renderLogo() void {
    c.DrawText("???", 280, 320, 80, c.WHITE);
}

// !FIXME: Add error checking
pub fn renderTitle() void {
    c.DrawText("Press any button to start", 360, 640, 40, c.RED);
}
