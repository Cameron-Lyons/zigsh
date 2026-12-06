# zigsh

A POSIX.1-2017 Shell Command Language implementation written in Zig.

## Building

A system install needs Zig 0.16 or later with libc support. You can also build
with `tools/zig.sh`. It prefers a `.toolchains/` copy of the pinned Zig version
from `build.zig.zon` (`0.16.0`), then a matching `zig` on `PATH`, then downloads
that pin into `.toolchains/`. Override with `$ZIG_BIN` or `$ZIG_DOWNLOAD_CHANNEL`.

```
tools/zig.sh build
```

Run tests:

```
tools/zig.sh build test
```

Run structural garden checks:

```
tools/zig.sh build garden
```

Run benchmarks:

```
tools/zig.sh build bench -Doptimize=ReleaseFast
```

Filter or tune the benchmark run:

```
tools/zig.sh build bench -Doptimize=ReleaseFast -- --filter parser
tools/zig.sh build bench -Doptimize=ReleaseFast -- --iterations 2000
tools/zig.sh build bench -Doptimize=ReleaseFast -- --list
```

Run the POSIX-focused subset of the Oil spec tests:

```sh
tools/oil-spec.sh
```

Run Oil spec tests in parallel:

```sh
tools/oil-spec.sh --jobs 4
# or via env var:
OIL_SPEC_JOBS=4 tools/oil-spec.sh
```

Run specific Oil spec files:

```sh
tools/oil-spec.sh smoke builtin-read builtin-printf
```

The runner writes logs and per-file stats to:

```sh
_tmp/oil-spec-results/
```

To see which Zig binary the repo will use:

```sh
tools/zig.sh --print-path
```

## Usage

```sh
# Interactive mode
./zig-out/bin/zigsh

# Execute a command
./zig-out/bin/zigsh -c 'echo hello world'

# Execute a script
./zig-out/bin/zigsh script.sh

# Read from stdin
echo 'echo hello' | ./zig-out/bin/zigsh -s
```

## Features

### Shell grammar
- Simple commands with assignments and redirections
- Pipelines and and-or lists (`&&`, `||`)
- Compound commands: `if`/`elif`/`else`, `while`, `until`, `for`, `case`
- Brace groups and subshells
- Functions with positional parameters
- Background execution with `&`
- Here-documents (`<<`, `<<-`)

### Word expansion
- Parameter expansion: `$var`, `${var}`, `${var:-default}`, `${var:=default}`, `${var:?error}`, `${var:+alt}`, `${#var}`, `${var%pat}`, `${var%%pat}`, `${var#pat}`, `${var##pat}`
- Command substitution: `$(cmd)` and `` `cmd` ``
- Arithmetic expansion: `$((expr))` with full C-like operator precedence
- Tilde expansion
- Pathname expansion (globbing): `*`, `?`, `[...]`
- Field splitting on `$IFS`

### Builtins
`:`, `true`, `false`, `exit`, `cd`, `pwd`, `export`, `unset`, `set`, `shift`,
`return`, `break`, `continue`, `echo`, `test`/`[`, `jobs`, `wait`, `kill`,
`trap`, `readonly`, `read`, `umask`, `type`, `getopts`, `.` (source), `eval`,
`exec`, `command`

### Interactive mode
- Line editor with raw terminal mode
- Cursor movement, insert, delete (arrow keys, Home, End, Ctrl+A/E/K/U/W/L)
- Command history with up/down arrow navigation
- History persistence (`~/.zigsh_history`)
- `PS1` prompt support
- Job notifications for background processes

### Job control
- Background jobs with `&`
- `jobs`, `wait`, `kill` builtins
- Signal handling and `trap`

### Shell options
`set -e` (errexit), `set -u` (nounset), `set -x` (xtrace), `set -f` (noglob),
`set -n` (noexec), `set -a` (allexport), `set -v` (verbose), `set -C` (noclobber),
`set -m` (monitor)

## Project structure

```
src/
  main.zig          Entry point and argument parsing
  shell.zig         Top-level shell struct and execution loop
  lexer.zig         POSIX 2.3 token recognition
  token.zig         Token types and reserved words
  parser.zig        Recursive descent parser
  ast.zig           AST node definitions
  expander.zig      Word expansion pipeline
  executor.zig      Command execution (fork/exec, pipes, builtins)
  builtins.zig      Builtin command implementations
  env.zig           Environment variables, functions, shell options
  redirect.zig      File descriptor redirection
  arithmetic.zig    Arithmetic expression evaluator
  glob.zig          Pathname expansion
  jobs.zig          Job table management
  signals.zig       Signal handling and traps
  line_editor.zig   Interactive line editor with history
  posix.zig         POSIX/libc wrapper functions
  types.zig         Shared type aliases
  errors.zig        Error types
  bench.zig         Benchmark suite run by zig build bench
```
