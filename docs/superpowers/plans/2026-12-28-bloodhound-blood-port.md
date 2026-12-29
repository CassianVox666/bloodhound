# Bloodhound → Blood Port — Implementation Plan

**Goal:** Port the Rust `bloodhound` TUI (junk cleaner, disk monitor, fs space mapper) to the
Blood programming language using the `batatui` TUI framework, preserving the full feature set
of the Rust original (app.rs 500L, cleaner.rs 259L, fsmap.rs 398L, main.rs 284L, scanner.rs 203L,
targets.rs 229L, ui.rs 1027L).

**Language/toolchain:** Blood 0.0.22. TUI framework: `batatui` package.
**Reference Rust source:** `src/*.rs` in this repo.

**Verification gate:** after EVERY task, run `blood check` and `blood test`. Both auto-sync disk.
Do not proceed to the next task until both pass.

---

## Repo Layout (target)

```
blood.toml               # package.blood: name, deps (batatui, std)
src/
  main.blood             # entry: CLI dispatch (scan / disks / map / tui), key handling
  app.blood              # App state machine, mode/tab enums, key → action
  scanner.blood          # junk-dir scan, size accumulation, parallel walk
  cleaner.blood          # clean engine, dry-run, journal write
  fsmap.blood            # statvfs disk info, directory map, usage bars
  targets.blood          # per-target cleanup logic (browser caches, etc.)
  ui.blood               # batatui widget tree: tabs, tables, gauges, help
  sysinfo.blood          # disk usage via statvfs FFI (no std equivalent)
  format.blood           # human_bytes / human_size helpers
tests/
  scanner_test.blood
  cleaner_test.blood
  fsmap_test.blood
  targets_test.blood
  format_test.blood
```

## Blood API Cheat Sheet (verified against std 0.0.22)

- `Vec<T>`: `std.Vec.new()`, `.push(v)`, `.len()` (NOT `.len`), `.get(i)` fails `NotFound`,
  `.get_view(i)` → `Option<view T>`, `.get_cloned(i)` → `Option<T>`, `.retain(f)` fails E,
  `.slice(from,to)` → `Vec<T>`, `.sort_by(cmp)` fails E, `.sort_unstable_by(cmp)`,
  `.contains(x)`, `.with_capacity(n)`, `std.Vec.push_entry` for Map<Vec> growth.
- `Map<K,V>`: `std.Map.new()`, `.insert(k,v)`, `.get(k)` fails `NotFound`,
  `.get_cloned(k)` → `Option<V>`, `.get_view(k)` → `Option<view V>`, `.lookup(k)` → `Option<V>`,
  `.ensure(k, init)` → u64 index, `.push_entry(k, item)`, `.index_of_opt(k)` → `Option<u64>`.
- `Set<T>`: `std.Set.new()`, `.insert(x)`, `.contains(x)`, `.contains_str(k)` for `Set<str>`.
- `str`: concat with `+`, `.push(s)` / `.push_byte(b)`, `.byte(i)`, `.len()`,
  `std.text.show(x)` → str (Show trait), `std.text.concat(a,b)`, `std.text.with_capacity(cap)`,
  `std.text.join(parts: Vec<str>, sep)`, `std.text.format_*` for timestamps.
- `OsPath` (`std.path.OsPath`): `.from_str(s)`, `.to_str()` fails `Malformed`,
  `.to_str_lossy()` → str (never fails), `.display_safe()` → str, `.is_absolute()`,
  `.is_empty()`, `.has_nul()`, `.view_of()` → `[u8]`, `.len()`.
- `std.path.parent_in(flavor, p)` → `Option<view str>`; `file_name_in(flavor, p)` fails `NotFound`.
- FS: `std.sys.Fs` (via `provide { std.sys.Host }`): `read_text(path)`, `write_text(path, s)`,
  `read_dir`/`DirFd` APIs under `std.os`. `std.os.DirFd.open_dir(path)` needs `std.os.Libc`
  fails `Errno`. `std.sys.Stat` fields: `.kind` (`std.sys.FileKind.Dir/.File/.Symlink`),
  `.len()`, `.inode`, `.dev`, `.mode`. Use `std.sys.stat_mode(st)` for raw mode.
  `std.sys.Fs.metadata(path)` → Stat (verify exact name with `blood guide std` at impl time).
- Time: `std.time.Clock.now()` → u64 ns (via `std.sys.Host`), `std.time.Timestamp`,
  `std.time.Duration { ns }`, `std.time.format_rfc3339(ts)`, `std.time.format_datetime_utc`.
- Concurrency: `std.tasks.par_for(items, f)` needs `Tasks`; `std.tasks.PoolTasks` layer.
  `std.sync.Channel.new<T: ?Discard + std.Portable>(cap)`, `.send`, `.try_send`, `.recv` fails,
  `.try_recv` → `Option`, `.close`, `Channel.sink(ch)` → `Sink<T>` with `.try_send`/`.send`.
- FFI (for `statvfs`): `extern service` + `ffi: Ffi { symbols: [...] }` in `blood.toml`;
  `@repr(C)` structs; `std.ffi.CStr.from_str(s)` needs `std.mem.Arena` (wrap in `provide { Arena }`);
  `std.ffi.Ptr<T>` / `std.ffi.MutPtr<T>` for raw pointers (needs `std.Unsafe`).
- Ownership: params borrow by default; `mut x: T` / `move x: T` at call sites; `let` is mutable
  (no `let mut`). `fails { E }` + `?` / `??`; `try {} catch {}`; `defer` / `errdefer`.
- Effects: `provide { std.sys.Host } { ... }` to get `Fs`, `Clock`, `Stdio`, etc.
  `needs { ... }` on fn headers. `std.os.args()` → `Vec<str>` (or `[str]`).
- Stdio: `std.sys.Stdio.write_out(bytes: [u8])` fails `IoError` (via Host).

## Task 1: Scaffold package + `blood.toml` + main entry

**Files:** `blood.toml`, `src/main.blood`

1. `blood new bloodhound-blood` is NOT what we want (repo already exists with Rust src). Instead:
   create `blood.toml` by hand:
   ```blood
   Package {
     name: "bloodhound"
     deps: [
       Dep { name: "batatui", version: "0.1" }   # verify exact version with `blood pkg list`
       Dep { name: "std" }
     ]
     ffi: Ffi { symbols: ["statvfs", "open"] }    # for sysinfo.blood
   }
   ```
   Run `blood pkg add batatui` to resolve the real dependency spec instead of guessing.
   `blood.toml` schema is verified by `blood check` after writing.
2. `src/main.blood`: parse argv (flags: `--dry-run`, `--map <path>`, `--disks`, `--scan <dir>`,
   `--no-tui`), dispatch to subcommand functions. Use `std.os.args()`.
3. Verify: `blood check` + `blood test` (empty test set is fine).

## Task 2: `format.blood` — human_bytes / human_size

**Files:** `src/format.blood`, `tests/format_test.blood`
Port `scanner.rs::format_bytes` (binary units KiB/MiB/GiB/TiB/PiB) and any `format_size`
variants from ui.rs. Pure functions, no I/O.
Tests: 0→"0 B", 1023→"1023 B", 1024→"1.0 KiB", 1536→"1.5 KiB", 1<<30→"1.0 GiB",
u64::MAX→"16.0 EiB" (or whatever the Rust test pins).

## Task 3: `targets.blood` — junk target catalog

**Files:** `src/targets.blood`, `tests/targets_test.blood`
Port `targets.rs`: `TargetDef { name, path, kind }`, `all_targets()` → `Vec<TargetDef>`,
`classify(path)` → target name or None. Pure data + logic; no FS access.
Tests: every target name present; classify of `~/.cache/firefox` → "browser-cache";
classify of `/tmp` → "tmp"; classify of unknown → None.

## Task 4: `scanner.blood` — junk scanner

**Files:** `src/scanner.blood`, `tests/scanner_test.blood`
Port `scanner.rs`: `scan_all(dirs: [str])` → `Vec<ScanEntry>`, `ScanEntry { path, size, kind }`.
Walk each dir with `std.os.DirFd`/`read_dir` recursion; accumulate sizes; parallelize with
`std.tasks.par_for` over top-level dirs (rayon equivalent). Handle permission errors by
skipping (Errno → skip, never fail the scan).
Tests: use `std.test.TempDir` — create a temp tree with known file sizes, scan, assert
totals and entry kinds. Skip-on-error test: create a 000-mode dir, assert scan continues.

## Task 5: `cleaner.blood` — clean engine + journal

**Files:** `src/cleaner.blood`, `tests/cleaner_test.blood`
Port `cleaner.rs`: `clean_entry(entry, dry_run)` → `CleanResult { freed, errors }`;
journal write to `~/.local/state/bloodhound/journal.jsonl` (or Rust's exact path — check
cleaner.rs). Dry-run must not delete. Journal append must be atomic-ish (write-then-rename
or append with flush).
Tests: TempDir with files; dry-run keeps files, reports freed; real run deletes;
journal line written with correct fields; missing file → error recorded, scan continues.

## Task 6: `sysinfo.blood` — statvfs disk info (FFI)

**Files:** `src/sysinfo.blood`, `tests/sysinfo_test.blood`
Port `fsmap.rs::list_disks` + `usage_bar`. Blood std has NO statvfs. Options:
(a) `extern service` binding `statvfs(path: std.ffi.CStr) -> i32` + `@repr(C) struct StatVfs`
    (Linux layout: `f_type u64, f_bsize u64, f_blocks u64, f_bfree u64, f_bavail u64, ...`),
    called inside `provide { std.mem.Arena }` with `CStr.from_str(path)`.
(b) Fallback: `std.sys.Fs` + `/proc/mounts` parse — only if FFI is refused by the toolchain.
Pick (a); the `ffi: Ffi { symbols: ["statvfs"] }` in blood.toml (Task 1) enables it.
`DiskInfo { mount, total, used, avail }`; `list_disks()` → `Vec<DiskInfo>` from /proc/mounts
deduped by device; `usage_bar(used, total, width)` → `str`.
Tests: `list_disks()` on the test host returns ≥1 entry with total > 0 (skip in CI-less env
if statvfs unavailable — guard with `??`); `usage_bar` exact-width tests.

## Task 7: `fsmap.blood` — directory mapper

**Files:** `src/fsmap.blood`, `tests/fsmap_test.blood`
Port `fsmap.rs::map_directory`: walk a dir tree, produce `MapEntry { path, size, depth }`,
roll up per-subdir totals, sort desc. Reuse scanner walk helpers. `map_directory(path)` →
`MapResult { entries, total }`.
Tests: TempDir nested tree; assert top-level entries sorted desc by size, totals match.

## Task 8: `app.blood` — state machine

**Files:** `src/app.blood`, `tests/app_test.blood`
Port `app.rs`: `App { mode, tab, scan_results, targets, selected, journal, dry_run, ... }`,
`AppMode { Scan, Disk, Map, Clean }`, `ActiveTab { Targets, Disks, Map, Journal }`,
`handle_key(app, key)` (key codes from batatui's event type), `new_app()`.
Pure state transitions; no I/O. Tests: mode transitions (q→Quit, tab cycling, scan→results),
selected index clamping, dry_run toggle.

## Task 9: `ui.blood` — batatui widget tree

**Files:** `src/ui.blood`
Port `ui.rs` (1027 lines — the biggest task). Split into:
- `render(app)` → draws tabs, content panel, status bar, help bar.
- Tab renderers: `render_targets`, `render_disks`, `render_map`, `render_journal`.
- Style constants ported from ui.rs (colors, borders, gauge styles).
Use batatui `Block`, `Gauge`, `Selection`, `Table`-equivalent widgets (check batatui's actual
widget set with `blood guide ui` / `blood pkg` docs at impl time; the probe files
`/tmp/batatui-probe/src/widgets/{block,gauge,selection}.blood` show the API surface).
No unit tests for pixel layout; verify by running the TUI (Task 11).

## Task 10: `main.blood` wiring + CLI subcommands

**Files:** `src/main.blood` (extend)
Wire `--scan`, `--disks`, `--map`, `--dry-run`, `--no-tui` to the engine + printers:
- `--disks` → `list_disks()` + print table (port `print_cli_disks`).
- `--map <path>` → `map_directory()` + print (port `print_cli_map`).
- `--scan` → `scan_all()` + print summary (port `print_cli_report`).
- default → TUI loop (Task 11).
Tests: run `blood run -- --disks` in a test? No — CLI output tests need a subprocess;
keep as manual smoke (Task 12) unless blood test can exec the binary.

## Task 11: TUI loop in main.blood

**Files:** `src/main.blood` (extend), `src/ui.blood`
Port `run_tui` + `handle_key`: batatui terminal init/restore (raw mode, alternate screen,
panic hook), event loop (poll keyboard, tick timer for disk refresh), draw each frame.
Key handling from `main.rs::handle_key` (q/ctrl-c quit, tab/shift-tab switch, up/down select,
space mark, c clean, d dry-run toggle, r rescan, m map mode, etc. — read main.rs exactly).
Manual verification: run the TUI in a terminal, exercise every key, confirm no crash.

## Task 12: Full verification + cleanup

1. `blood check` + `blood test` (all tests green).
2. `blood lint`.
3. Smoke: `blood run -- --disks`, `--map /usr`, `--scan`, TUI interactive run.
4. Delete any throwaway probe files (`/tmp/batatui-probe` is outside repo; leave it).
5. Report: feature parity matrix (Rust feature → Blood status), test counts, any gaps.

---

## Risks & unknowns (resolve at impl time, do NOT guess in code)

1. **batatui widget API**: exact widget names/constructors — read `blood guide ui`,
   `blood pkg` docs, and the probe files before Task 9.
2. **statvfs FFI**: whether `extern service` + `ffi.symbols` works for `statvfs` with a
   `@repr(C)` struct out-param. If refused, fall back to `/proc/mounts` + `std.stat` walk.
3. **std.sys.Fs metadata API**: exact name for stat (`metadata` vs `stat` vs `DirFd` method) —
   `blood guide std` at impl time.
4. **Channel Portable bound**: `ScanProgress` messages need `std.Portable`; verify a plain
   `struct` of `str`/`u64`/`Vec<u8>` satisfies it structurally, else send `str` only.
5. **Parallel scan**: `std.tasks.par_for` needs `Tasks` layer; confirm `PoolTasks` provide
   works in a `main` context.

## Execution method

Tasks are sequential (each depends on the previous for shared types), but Task 2 (format)
and Task 3 (targets) are independent of Tasks 4–7 and could run in parallel. Recommend
**inline execution** (executing-plans skill): the tasks are tightly coupled through shared
types and the whole port is one coherent unit; subagent fan-out would need more coordination
than it saves.