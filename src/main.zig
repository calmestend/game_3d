// ROGUE LIKE GAME
// TODO
// _____________________________________
// - [x] Player Movement // Almost
// - [ ] Enemies -> Types  (Adult figure, yourself, depression, hands, sex, alcohol abuse, rape)
// - [ ] Sanity -> 0% 25% 50% 75% 100% (Change the world)
// - [ ] Collectibles
// - [ ] Procedural World
// - [ ] Procedural structures ("chests", "enemies", "obstacles")
// - [ ] Gambling
// - [ ] Custom Models

const std = @import("std");
const screens = @import("screens.zig");
const c = @cImport({
    @cInclude("raylib.h");
    @cInclude("raymath.h");
});

pub const GameSettings = struct { screen_width: i16, screen_height: i16, screen_title: [*:0]const u8, fps: i16 };

pub const GameScreen = enum {
    LOGO,
    TITLE,
    GAMEPLAY,
};

const GRAVITY: f32 = 32;
const MAX_SPEED: f32 = 20;
const CROUCH_SPEED: f32 = 5;
const JUMP_FORCE: f32 = 12;
const MAX_ACCEL: f32 = 150;

const FRICTION: f32 = 6;
const AIR_DRAG: f32 = 0.98;

const CONTROL: f32 = 15;
const CROUCH_HEIGHT: f32 = 0;
const STAND_HEIGHT: f32 = 1;
const BOTTOM_HEIGHT: f32 = 0.5;

const NORMALIZE_INPUT: f16 = 0;

const Body = struct {
    position: c.Vector3,
    velocity: c.Vector3,
    dir: c.Vector3,
    is_grounded: bool,
};

const sensitivity: c.Vector2 = .{ .x = 0.001, .y = 0.001 };

var player: Body = .{
    .position = .{ .x = 0, .y = 0, .z = 0 },
    .velocity = .{ .x = 0, .y = 0, .z = 0 },
    .dir = .{ .x = 0, .y = 0, .z = 0 },
    .is_grounded = true,
};
var look_rotation: c.Vector2 = .{ .x = 0, .y = 0 };
var head_timer: f32 = 0;
var walk_lerp: f32 = 0;
var head_lerp: f32 = STAND_HEIGHT;
var lean: c.Vector2 = .{ .x = 0, .y = 0 };

pub fn main() !void {
    const settings: GameSettings = .{ .fps = 60, .screen_height = 1080, .screen_width = 1920, .screen_title = "porn" };

    c.SetTargetFPS(settings.fps);

    c.InitWindow(settings.screen_width, settings.screen_height, settings.screen_title);
    defer c.CloseWindow();

    // var camera: c.Camera3D = std.mem.zeroes(c.Camera3D);
    // camera.position = .{ .x = player.position.x, .y = player.position.y + BOTTOM_HEIGHT + head_lerp, .z = player.position.z };
    // camera.fovy = 103;
    // camera.projection = c.CAMERA_PERSPECTIVE;

    var camera: c.Camera3D = .{
        .position = .{ .x = 10, .y = 10, .z = 10 },
        .target = .{ .x = 0, .y = 0, .z = 0 },
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = 45,
        .projection = c.CAMERA_PERSPECTIVE,
    };

    c.DisableCursor();
    updateCameraFps(&camera);

    while (!c.WindowShouldClose()) {
        const mouse_delta: c.Vector2 = c.GetMouseDelta();
        look_rotation.x -= mouse_delta.x * sensitivity.x;
        look_rotation.y += mouse_delta.y * sensitivity.y;

        const d_pressed: i32 = @intFromBool(c.IsKeyDown(c.KEY_D));
        const a_pressed: i32 = @intFromBool(c.IsKeyDown(c.KEY_A));

        const w_pressed: i32 = @intFromBool(c.IsKeyDown(c.KEY_W));
        const s_pressed: i32 = @intFromBool(c.IsKeyDown(c.KEY_S));

        const sideway: f32 = @floatFromInt(d_pressed - a_pressed);
        const forward: f32 = @floatFromInt(w_pressed - s_pressed);

        const crouching: bool = c.IsKeyDown(c.KEY_C);
        const jump_pressed: bool = c.IsKeyPressed(c.KEY_SPACE);
        updateBody(&player, look_rotation.x, sideway, forward, jump_pressed, crouching);

        const delta: f32 = c.GetFrameTime();
        head_lerp = c.Lerp(head_lerp, if (crouching) CROUCH_HEIGHT else STAND_HEIGHT, 20 * delta);
        camera.position = .{ .x = player.position.x, .y = player.position.y + BOTTOM_HEIGHT + head_lerp, .z = player.position.z };

        if (player.is_grounded and ((forward != 0) or (sideway != 0))) {
            head_timer += delta * 3.0;
            walk_lerp = c.Lerp(walk_lerp, 1.0, 10.0 * delta);
            camera.fovy = c.Lerp(camera.fovy, 55.0, 5.0 * delta);
        } else {
            walk_lerp = c.Lerp(walk_lerp, 0.0, 10.0 * delta);
            camera.fovy = c.Lerp(camera.fovy, 60.0, 5.0 * delta);
        }

        lean.x = c.Lerp(lean.x, sideway * 0.02, 10.0 * delta);
        lean.y = c.Lerp(lean.y, forward * 0.015, 10.0 * delta);

        updateCameraFps(&camera);

        c.ClearBackground(c.RAYWHITE);

        c.BeginMode3D(camera);

        drawLevel();

        c.EndMode3D();

        // Draw 2D UI elements
        c.DrawRectangle(5, 5, 330, 100, c.Fade(c.SKYBLUE, 0.5));
        c.DrawRectangleLines(5, 5, 330, 100, c.BLUE);

        c.DrawText("Debug mode", 15, 15, 10, c.BLACK);

        var buffer: [100]u8 = undefined;
        const pos_text = std.fmt.bufPrintZ(&buffer, "Position: {d:.2},{d:.2},{d:.2}", .{
            player.position.x,
            player.position.y,
            player.position.z,
        }) catch "Error";
        c.DrawText(pos_text, 15, 30, 10, c.BLACK);

        var buffer2: [100]u8 = undefined;
        const cam_text = std.fmt.bufPrintZ(&buffer2, "Camera Target: {d:.2},{d:.2},{d:.2}", .{
            camera.target.x,
            camera.target.y,
            camera.target.z,
        }) catch "Error";
        c.DrawText(cam_text, 15, 60, 10, c.BLACK);

        var buffer3: [100]u8 = undefined;
        const cam_up_text = std.fmt.bufPrintZ(&buffer3, "Camera Up: {d:.2},{d:.2},{d:.2}", .{
            camera.up.x,
            camera.up.y,
            camera.up.z,
        }) catch "Error";
        c.DrawText(cam_up_text, 15, 75, 10, c.BLACK);

        var buffer4: [100]u8 = undefined;
        const mouse_text = std.fmt.bufPrintZ(&buffer4, "Mouse: {d:.2},{d:.2}", .{
            mouse_delta.x,
            mouse_delta.y,
        }) catch "Error";
        c.DrawText(@ptrCast(mouse_text), 15, 45, 10, c.BLACK);

        c.EndDrawing();
    }
}

fn updateBody(body: *Body, rot: f32, side: f32, forward: f32, jump_pressed: bool, cruch_hold: bool) void {
    var input: c.Vector2 = .{ .x = side, .y = -forward };

    // Slow diagonal movement
    if (side != 0 and forward != 0) {
        input = c.Vector2Normalize(input);
    }

    const delta: f32 = c.GetFrameTime();

    if (!body.is_grounded) {
        body.velocity.y -= GRAVITY * delta;
    }

    if (body.is_grounded and jump_pressed) {
        body.velocity.y = JUMP_FORCE;
        body.is_grounded = false;

        // Sound can be played at this moment
        //SetSoundPitch(fxJump, 1.0f + (GetRandomValue(-100, 100)*0.001));
        //PlaySound(fxJump);
    }

    const front: c.Vector3 = .{ .x = c.sinf(rot), .y = 0, .z = c.cosf(rot) };
    const right: c.Vector3 = .{ .x = c.cosf(-rot), .y = 0, .z = c.sinf(-rot) };

    const desired_dir: c.Vector3 = .{ .x = input.x * right.x + input.y * front.x, .y = 0, .z = input.x * right.z + input.y * front.z };
    body.dir = c.Vector3Lerp(body.dir, desired_dir, CONTROL * delta);

    const decel: f32 = if (body.is_grounded) FRICTION else AIR_DRAG;

    var hvel: c.Vector3 = .{ .x = body.velocity.x * decel, .y = 0, .z = body.velocity.z * decel };
    const hvel_length: f32 = c.Vector3Length(hvel);

    if (hvel_length < (MAX_SPEED * 0.01)) {
        hvel = .{ .x = 0, .y = 0, .z = 0 };
    }

    // This is what creates strafing
    const speed: f32 = c.Vector3DotProduct(hvel, body.dir);

    // Whenever the amount of acceleration to add is clamped by the maximum acceleration constant,
    // a Player can make the speed faster by bringing the direction closer to horizontal velocity angle
    const max_speed: f32 = if (cruch_hold) CROUCH_SPEED else MAX_SPEED;

    const accel: f32 = c.Clamp(max_speed - speed, 0, MAX_ACCEL * delta);
    hvel.x += body.dir.x * accel;
    hvel.z += body.dir.z * accel;

    body.velocity.x = hvel.x;
    body.velocity.z = hvel.z;

    body.position.x += body.velocity.x * delta;
    body.position.y += body.velocity.y * delta;
    body.position.z += body.velocity.z * delta;

    // Fancy collision system against the floor
    if (body.position.y <= 0.0) {
        body.position.y = 0.0;
        body.velocity.y = 0.0;
        body.is_grounded = true;
    }
}

fn updateCameraFps(camera: *c.Camera) void {
    const up: c.Vector3 = .{ .x = 0, .y = 1, .z = 0 };
    const target_offset: c.Vector3 = .{ .x = 0, .y = 0, .z = -1 };

    // Left and right (yaw)
    const yaw: c.Vector3 = c.Vector3RotateByAxisAngle(target_offset, up, look_rotation.x);

    // Clamp view up
    var max_angle_up = c.Vector3Angle(up, yaw);
    max_angle_up -= 0.001;
    if (-(look_rotation.y) > max_angle_up) {
        look_rotation.y = -max_angle_up;
    }

    // Clamp view down
    var max_angle_down = c.Vector3Angle(c.Vector3Negate(up), yaw);
    max_angle_down *= -1.0;
    max_angle_down += 0.001;
    if (-(look_rotation.y) < max_angle_down) {
        look_rotation.y = -max_angle_down;
    }

    // Up and down
    const right: c.Vector3 = c.Vector3Normalize(c.Vector3CrossProduct(yaw, up));

    // Rotate view vector around right axis
    var pitch_angle = -look_rotation.y - lean.y;
    pitch_angle = c.Clamp(pitch_angle, -c.PI / 2 + 0.0001, c.PI / 2 - 0.0001);
    const pitch: c.Vector3 = c.Vector3RotateByAxisAngle(yaw, right, pitch_angle);

    // Head animation
    camera.up = up;

    // Set camera target
    camera.target = c.Vector3Add(camera.position, pitch);
}

fn drawLevel() void {
    const floor_extent: i16 = 50;
    const tile_size: f16 = 5;
    const tile_color: c.Color = .{
        .r = 150,
        .g = 200,
        .b = 200,
        .a = 255,
    };

    var y: i32 = -floor_extent;
    while (y < floor_extent) {
        y = y + 1;
        var x: i32 = -floor_extent;
        while (x < floor_extent) {
            x = x + 1;
            const x_f16: f16 = @floatFromInt(x);
            const y_f16: f16 = @floatFromInt(y);
            if ((y & 1) != 0 and (x & 1) != 0) {
                c.DrawPlane(.{ .x = x_f16 * tile_size, .y = 0, .z = y_f16 * tile_size }, .{ .x = tile_size, .y = tile_size }, tile_color);
            } else if ((y & 1) == 0 and (x & 1) == 0) {
                c.DrawPlane(.{ .x = x_f16 * tile_size, .y = 0, .z = y_f16 * tile_size }, .{ .x = tile_size, .y = tile_size }, c.LIGHTGRAY);
            }
        }
    }

    const tower_size: c.Vector3 = .{
        .x = 16,
        .y = 32,
        .z = 16,
    };
    const tower_color: c.Color = .{ .r = 150, .g = 200, .b = 200, .a = 255 };
    var tower_pos: c.Vector3 = .{ .x = 16, .y = 16, .z = 16 };

    c.DrawCubeV(tower_pos, tower_size, tower_color);
    c.DrawCubeWiresV(tower_pos, tower_size, c.DARKBLUE);

    tower_pos.x *= -1;
    c.DrawCubeV(tower_pos, tower_size, tower_color);
    c.DrawCubeWiresV(tower_pos, tower_size, c.DARKBLUE);

    tower_pos.z *= -1;
    c.DrawCubeV(tower_pos, tower_size, tower_color);
    c.DrawCubeWiresV(tower_pos, tower_size, c.DARKBLUE);

    tower_pos.x *= -1;
    c.DrawCubeV(tower_pos, tower_size, tower_color);
    c.DrawCubeWiresV(tower_pos, tower_size, c.DARKBLUE);

    c.DrawSphere(.{ .x = 300.0, .y = 300.0, .z = 0.0 }, 100.0, .{ .r = 255, .g = 0, .b = 0, .a = 255 });
}
