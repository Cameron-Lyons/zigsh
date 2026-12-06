const std = @import("std");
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
