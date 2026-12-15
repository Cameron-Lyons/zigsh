const std = @import("std");
const arithmetic = @import("arithmetic.zig");
const Environment = @import("env.zig").Environment;
const posix = @import("posix.zig");
const types = @import("types.zig");

/// POSIX portable name: [A-Za-z_][A-Za-z0-9_]*.
/// Character classification lives in types.isNameStart / isNameCont — call those
/// for scanners, and this helper for a complete identifier.
pub fn isValidVarName(name: []const u8) bool {
    if (name.len == 0) return false;
    if (!types.isNameStart(name[0])) return false;
    for (name[1..]) |ch| {
        if (!types.isNameCont(ch)) return false;
    }
    return true;
}

test "isValidVarName" {
    try std.testing.expect(isValidVarName("PATH"));
    try std.testing.expect(isValidVarName("_"));
    try std.testing.expect(isValidVarName("_1a"));
    try std.testing.expect(!isValidVarName(""));
    try std.testing.expect(!isValidVarName("1abc"));
    try std.testing.expect(!isValidVarName("a-b"));
    try std.testing.expect(!isValidVarName("a.b"));
}

fn isExecutableNonDir(path: []const u8) bool {
    const path_z = std.posix.toPosixPath(path) catch return false;
    if (!posix.access(&path_z, posix.X_OK)) return false;
    const st = posix.stat(&path_z) catch return false;
    return st.mode & posix.S_IFMT != posix.S_IFDIR;
}

pub fn findInPathNonDir(name: []const u8, env: *Environment, path_buf: []u8) ?[]const u8 {
    if (std.mem.indexOfScalar(u8, name, '/') != null) {
        return if (isExecutableNonDir(name)) name else null;
    }

    if (env.getCachedCommand(name)) |cached| {
        if (isExecutableNonDir(cached)) return cached;
        env.removeCachedCommand(name);
    }

    const path_env = env.get("PATH") orelse "/usr/bin:/bin";
    var iter = std.mem.splitScalar(u8, path_env, ':');
    while (iter.next()) |dir| {
        const full = std.fmt.bufPrint(path_buf, "{s}/{s}", .{ dir, name }) catch continue;
        if (!isExecutableNonDir(full)) continue;
        env.cacheCommand(name, full) catch return full;
        return env.getCachedCommand(name) orelse full;
    }
    return null;
}

const ArithAdapter = struct {
    var current_env: ?*Environment = null;

    fn lookupSimple(name: []const u8) ?[]const u8 {
        return current_env.?.get(name);
    }

    fn setterSimple(name: []const u8, val: i64) void {
        var buf: [32]u8 = undefined;
        const val_str = std.fmt.bufPrint(&buf, "{d}", .{val}) catch return;
        current_env.?.set(name, val_str, false) catch {};
    }

    fn lookupSubscripted(name: []const u8) ?[]const u8 {
        const env = current_env.?;
        if (env.getSubscripted(name)) |v| return v;
        if (std.mem.indexOfScalar(u8, name, '[') == null) {
            if (env.getArray(name)) |elems| {
                if (elems.len > 0) return elems[0];
            }
        }
        if (env.options.nounset) {
            posix.writeAll(2, "zigsh: ");
            posix.writeAll(2, name);
            posix.writeAll(2, ": unbound variable\n");
            env.should_exit = true;
            env.exit_value = 1;
        }
        return null;
    }

    fn setterSubscripted(name: []const u8, val: i64) void {
        const env = current_env.?;
        var buf: [32]u8 = undefined;
        const val_str = std.fmt.bufPrint(&buf, "{d}", .{val}) catch return;
        if (std.mem.indexOfScalar(u8, name, '[') == null) {
            if (env.getArray(name) != null) {
                env.setArrayElement(name, 0, val_str) catch {};
                return;
            }
        }
        env.setSubscripted(name, val_str) catch {
            env.set(name, val_str, false) catch {};
        };
    }
};

pub fn evalArith(env: *Environment, expr: []const u8) arithmetic.ArithError!i64 {
    const prev = ArithAdapter.current_env;
    ArithAdapter.current_env = env;
    defer ArithAdapter.current_env = prev;
    return arithmetic.Arithmetic.evaluate(expr, &ArithAdapter.lookupSimple);
}

pub fn evalArithWithSetter(env: *Environment, expr: []const u8) arithmetic.ArithError!i64 {
    const prev = ArithAdapter.current_env;
    ArithAdapter.current_env = env;
    defer ArithAdapter.current_env = prev;
    return arithmetic.Arithmetic.evaluateWithSetter(expr, &ArithAdapter.lookupSimple, &ArithAdapter.setterSimple);
}

pub fn evalArithSubscripted(env: *Environment, expr: []const u8) arithmetic.ArithError!i64 {
    const prev = ArithAdapter.current_env;
    ArithAdapter.current_env = env;
    defer ArithAdapter.current_env = prev;
    return arithmetic.Arithmetic.evaluateWithSetter(expr, &ArithAdapter.lookupSubscripted, &ArithAdapter.setterSubscripted);
}

pub fn isVarSet(env: *Environment, operand: []const u8) bool {
    if (std.mem.indexOfScalar(u8, operand, '[')) |bracket| {
        if (operand.len > bracket + 2 and operand[operand.len - 1] == ']') {
            const base = operand[0..bracket];
            const subscript = operand[bracket + 1 .. operand.len - 1];
            if (std.mem.eql(u8, subscript, "@") or std.mem.eql(u8, subscript, "*")) {
                return env.getArray(base) != null;
            }
            const idx = evalArith(env, subscript) catch return false;
            const elems = env.getArray(base) orelse return false;
            const effective_idx: usize = if (idx < 0) blk: {
                const neg: usize = @intCast(-idx);
                if (neg > elems.len) return false;
                break :blk elems.len - neg;
            } else @intCast(idx);
            return effective_idx < elems.len;
        }
    }
    if (env.getArray(operand)) |elems| {
        return elems.len > 0;
    }
    return env.get(operand) != null;
}
