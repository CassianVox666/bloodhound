# Bloodhound Revamp Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rename the old tool → Bloodhound, delete all Rust code, and ship five built-in themes with two customization interfaces (in-app menu + config file) that control the same persisted key.

**Architecture:** The canonical app is the Blood port (`src/*.blood`, namespace renamed to `bloodhound`, 103 tests, `blood check`/`blood test` green). Themes live in a new `src/theme.blood` module: a `Theme` struct of semantic `batatui.Color` fields with five built-in palettes (Kanagawa, Tokyonight, Nord, Nothing-Dark, Retro Terminal), JSON load/save at `~/.config/bloodhound/config.toml`, and an in-app `Theme` mode with a selection menu. `src/ui.blood` is refactored so every color flows from `app.theme`; `src/app.blood` gains theme state + key handling. Rust files and build output are deleted outright; the Nix package switches to `blood build`.

**Tech Stack:** Blood language 0.0.22, vendored `batatui` (TUI framework), `std.sys.Fs`/`std.sys.Env`/`std.json`.

**Spec:** the user's revamp request (rename, delete Rust, 5 themes, 2 customization interfaces, verify, report).

## Global Constraints

- Name: `Bloodhound` (display), `bloodhound` (binary/package/module/config dir). Zero old-name matches in the repository after the change (git-ignored `target/`, `.blood/`, `.git/` excluded).
- No aliases, symlinks, or compatibility shims for the old name.
- Delete every `*.rs`, `Cargo.toml`, `Cargo.lock`, and the Rust build output directory (`target/`); keep all other files.
- Five built-in themes: Kanagawa, Tokyonight, Nord, Nothing-Dark, Retro Terminal.
- Two theme interfaces control the same theme keys and write one persisted value: the config file `~/.config/bloodhound/config.toml` (key `theme`) and the in-app menu.
- Build command: `blood build`. Test command: `blood test`. Run `blood check` after edits per AGENTS.md.
- Do not rewrite deleted Rust code in another language.

## File Structure

| File | Action | Responsibility |
|---|---|---|
| `src/theme.blood` | Create | `Theme` struct, five built-in palettes, name lookup, JSON parse/serialize, config file load/save |
| `src/theme_tests.blood` | Create | Tests: palette completeness, lookup, JSON round-trip, unknown/missing handling |
| `src/app.blood` | Modify | `App.theme`, `theme_open`, `theme_selected`; `Theme` mode in `AppMode`; theme key handling; `new_app_with` loads persisted theme |
| `src/app_tests.blood` | Modify | Tests: default theme, theme menu open/select/persist, unknown theme falls back |
| `src/ui.blood` | Modify | Route every color through `app.theme`; add theme menu render; header title `bloodhound v0.2`; footer hints |
| `src/main.blood` | Modify | Namespace, usage/version/report strings; load theme in `tui_app`; persist theme on quit; theme mode job no-op |
| `package.blood`, `flake.nix`, `package.nix`, `package-lock.json`, `package.json`, `.gitignore`, `README.md`, `AGENTS.md` | Modify | Rename references; Nix builds the Blood binary |
| `src/*.rs`, `Cargo.toml`, `Cargo.lock`, `target/`, old binary | Delete | Rust code and build output |
| `vendor/batatui/tools/bench/{main.rs,Cargo.toml.in,Cargo.lock}`, `vendor/batatui/tools/bench/run.py` | Modify/Delete | Rust bench harness is Rust tooling: delete its Rust files and the script that consumes them |

## Task 1: Rename the project to Bloodhound

**Files:**
- Modify: every file containing the old name (see constraint list)
- Delete: none (deletion is Task 2)

- [ ] **Step 1: Replace name in all Blood sources** — `src/*.blood`: `namespace <old>` → `namespace bloodhound` (15 files); test temp prefixes `<old>_*` → `bloodhound_*`; `src/targets_tests.blood` qualified calls `<old>.matches_patterns(...)` → `bloodhound.matches_patterns(...)`; `src/main.blood` usage/version/report strings (`Usage: <old>` → `Usage: bloodhound`, `"<old> 0.2.0"` → `"bloodhound 0.2.0"`, `<old> report` → `bloodhound report`); `src/ui.blood` comment + header title ` <old> v0.2 ` → ` bloodhound v0.2 `.
- [ ] **Step 2: Rename packaging/config files** — `package.blood` (`name` + `entry`), `package.json` (name), `package-lock.json` (root name), `.gitignore` (`/<old>` → `/bloodhound`), `flake.nix` (package/app/overlay attrs), `package.nix` (pname/mainProgram/description), `README.md` (title + all build/run commands), `AGENTS.md` (name mentions).
- [ ] **Step 3: Verify** — `grep -rni <old-name> --exclude-dir=.git --exclude-dir=target --exclude-dir=.blood --exclude-dir=vendor .` lists only files deleted in Task 2 (`src/*.rs`, `Cargo.*`, old binary) and the historical plan doc; `blood check` passes.
- [ ] **Step 4: Commit** — `feat: rename project to Bloodhound`.

## Task 2: Delete the Rust code

**Files:**
- Delete: `src/*.rs` (8 files), `Cargo.toml`, `Cargo.lock`, `target/`, built binary (untracked)
- Delete: `vendor/batatui/tools/bench/main.rs`, `Cargo.toml.in`, `Cargo.lock`, and `vendor/batatui/tools/bench/run.py` (consumes those Rust files)
- Modify: `.gitignore` (drop now-dead Rust artifact entries)

- [ ] **Step 1: Delete files** — `git rm` the tracked Rust files; `rm -rf target/` and the stale old binary.
- [ ] **Step 2: Verify** — `find . -name '*.rs' -not -path './.git/*' -not -path './target/*'` prints nothing; `git ls-files | grep -E '\.rs$|Cargo'` prints nothing.
- [ ] **Step 3: Commit** — `chore: delete Rust code and build output`.

## Task 3: Ship the built-in themes

**Files:**
- Create: `src/theme.blood`, `src/theme_tests.blood`

**Interfaces:**
- Produces (used by Tasks 4–5):
  - `@derive(Copy) pub struct Theme { name: str, bg: batatui.Color, panel: batatui.Color, title: batatui.Color, accent: batatui.Color, muted: batatui.Color, text: batatui.Color, highlight: batatui.Color, ok: batatui.Color, warn: batatui.Color, danger: batatui.Color, special: batatui.Color }`
  - `pub fn builtin_themes() -> Vec<Theme>` — the five palettes in display order.
  - `pub fn theme_by_name(name: str) -> Option<Theme>` — case-insensitive lookup; `.None` when unknown.
  - `pub fn default_theme() -> Theme` — Kanagawa.
  - `pub fn parse_theme_json(text: str) -> Option<str>` — reads `{"theme": "<name>"}`, returns the name when it matches a built-in.
  - `pub fn theme_json(theme_name: str) -> str` — `{"theme": "<name>"}`.
  - `pub fn config_path() -> str` — `$XDG_CONFIG_HOME/bloodhound/config.toml` or `$HOME/.config/bloodhound/config.toml`; `""` when neither is set.
  - `pub fn load_theme_path() -> Theme` — reads the config file, falls back to `default_theme()` on any error.
  - `pub fn save_theme_path(theme_name: str) -> bool` — writes the config file (creates the directory); `false` on failure.

- [ ] **Step 1: Write failing tests** in `src/theme_tests.blood` (namespace `bloodhound`, `provide { std.sys.MemFs }` + `Env.Test` where filesystem/`HOME` is touched):
  - `builtin themes list the five palettes in order` — names and count == 5.
  - `theme lookup is case-insensitive and rejects unknown names` — `theme_by_name("nord")` is `.Some`, `theme_by_name("NO DELTA")` is `.None`.
  - `theme json round-trips the persisted key` — `parse_theme_json(theme_json("Nord"))` == `.Some("Nord")`; `parse_theme_json("{}")` == `.None`; `parse_theme_json("not json")` == `.None`.
  - `load_theme_path reads the persisted theme` — write `{"theme": "Nord"}` to a TempDir config, set `HOME`, assert `.Some` name == "Nord".
  - `save_theme_path writes the single key` — save "Tokyonight", read the file back, assert it contains `"theme"` and `"Tokyonight"` and nothing else.
  - `missing or broken config falls back to the default theme` — no file / garbage file → `.Some("Kanagawa")`.
- [ ] **Step 2: Run** `blood test src/theme_tests.blood` — FAIL (module missing).
- [ ] **Step 3: Implement `src/theme.blood`** — the struct and five palettes (exact hex values below), lookup, JSON helpers via `std.json` (encode/decode on a small `@derive(std.Json)` struct), config path + load/save with `std.sys.Fs`/`std.sys.Env`, all failures swallowed to defaults (theme is cosmetic; the app must never crash on a bad config).
- [ ] **Step 4: Run** `blood test src/theme_tests.blood` — PASS.
- [ ] **Step 5: Commit** — `feat: add built-in themes module`.

### Theme palettes (exact values)

| Role | Kanagawa | Tokyonight | Nord | Nothing-Dark | Retro Terminal |
|---|---|---|---|---|---|
| bg | `#16161d` | `#1a1b26` | `#2e3440` | `#050505` | `#000000` |
| panel | `#1f1f28` | `#24283b` | `#3b4252` | `#111111` | `#0a0a0a` |
| title | `#c8c093` | `#7aa2f7` | `#88c0d0` | `#e8e8e8` | `#33ff33` |
| accent | `#7e9cd8` | `#7dcfff` | `#81a1c1` | `#ffffff` | `#00ff00` |
| muted | `#727169` | `#565f89` | `#616e88` | `#6a6a6a` | `#00aa00` |
| text | `dcd7ba` | `c0caf5` | `d8dee9` | `e8e8e8` | `00cc00` |
| highlight | `#2d4f67` | `#33467c` | `#434c5e` | `#222222` | `#003300` |
| ok | `#98bb6c` | `#9ece6a` | `#a3be8c` | `#00ff00` | `#00ff00` |
| warn | `#e6c384` | `#e0af68` | `#ebcb8b` | `#ffffff` | `#ffff00` |
| danger | `#ff5d62` | `#f7768e` | `#bf616a` | `#ff3333` | `#ff0000` |
| special | `#957fb8` | `#bb9af7` | `#b48ead` | `#888888` | `#00ffff` |

## Task 4: Wire themes into the app (state + persistence + tests)

**Files:**
- Modify: `src/app.blood` (App fields, `AppMode.Theme`, `new_app_with`, `handle_key_input`), `src/app_tests.blood`, `src/main.blood` (`tui_app` loads theme; quit persists theme)

**Interfaces:**
- Consumes: Task 3's `Theme`, `default_theme`, `theme_by_name`, `load_theme_path`, `save_theme_path`, `builtin_themes`.
- Produces: `App.theme: Theme`, `App.theme_open: bool`, `App.theme_selected: u64`; `AppMode.Theme`; `handle_key_input` opens/closes/moves/applies in `Theme` mode.

- [ ] **Step 1: Write failing tests** in `src/app_tests.blood` (within existing `provide { std.sys.Host }` blocks):
  - `new_app_with loads the persisted theme` — TempDir config with `{"theme": "Nord"}`, `HOME` set → `app.theme.name == "Nord"`.
  - `new_app_with falls back when the config is missing` — no config → `"Kanagawa"`.
  - `theme menu opens, navigates, and applies` — open via `t`, Down×2, Enter → `app.theme.name == "Tokyonight"`, `app.theme_open == false`, mode back to `.Browsing`.
  - `applying a theme persists the key` — after applying, the config file contains `"Tokyonight"`.
  - `theme menu Esc closes without changing the theme`.
- [ ] **Step 2: Run** `blood test src/app_tests.blood` — FAIL (fields/mode missing).
- [ ] **Step 3: Implement** — `AppMode.Theme` variant; `App` fields; `new_app_with` calls `load_theme_path()`; `handle_key_input` gains a `.Theme` arm (Up/Down move `theme_selected` within `builtin_themes().len()`, Enter applies + `save_theme_path`, Esc cancels; `t` opens the menu from `.Browsing`); `run_tui`/`tui_app` load theme once at startup and persist on quit.
- [ ] **Step 4: Run** `blood test` — PASS (all suites).
- [ ] **Step 5: Commit** — `feat: wire theme state and persistence into the app`.

## Task 5: Theme the TUI and add the theme menu (UI revamp)

**Files:**
- Modify: `src/ui.blood` (all color literals → `app.theme.*`; new `render_theme_modal`; header title; footer hints), `src/main.blood` (usage text mentions the theme key)

- [ ] **Step 1: Route every color through the theme** — replace `st_fg(.Cyan)`-style calls and the `TREEMAP_COLORS`/`usage_color`/`focus_border`/`highlight_style`/`header_style` helpers with theme-field lookups (`app.theme.accent`, `.title`, `.muted`, `.text`, `.highlight`, `.ok`, `.warn`, `.danger`, `.special`, `.panel` for borders). Treemap palette cycles `accent → ok → warn → special → muted` (10 slots).
- [ ] **Step 2: Add the theme menu modal** — `render_theme_modal(mut frame, app)` lists the five built-in themes with the selected row highlighted and the active theme marked; drawn when `app.mode is .Theme` (or `app.theme_open`), centered like the other modals.
- [ ] **Step 3: Update chrome** — header title ` bloodhound v0.2 `; footer key hints include `[t] Themes` on both tabs; usage string documents the config file and `t` key.
- [ ] **Step 4: Verify** — `blood check` passes; `blood test` passes; `blood build -o /tmp/bh-smoke` succeeds.
- [ ] **Step 5: Commit** — `feat: revamp TUI with theme-driven colors and theme menu`.

## Task 6: Verify and report

- [ ] **Step 1:** `grep -rni <old-name>` (excluding `.git`, `.blood`, `target/`) → zero matches.
- [ ] **Step 2:** `find . -name '*.rs' -not -path './.git/*' -not -path './target/*'` → empty.
- [ ] **Step 3:** `blood build` and `blood test` → both pass.
- [ ] **Step 4:** Run the TUI under tmux; for each of the five themes set the config key and screenshot; confirm the header/borders/status colors differ per theme and the theme menu renders.
- [ ] **Step 5:** Report deleted files, renamed references, added themes, and each verification step with its result.

## Review Focus

1. Config file missing / unreadable / garbage → app must start with the default theme, never crash (Task 3 tests).
2. Config with an unknown theme name → fall back to default (Task 3 + 4 tests).
3. Config directory does not exist → `save_theme_path` creates it (Task 3 test).
4. Terminal smaller than the theme menu → menu must clip, not panic (Task 5, verified by running the TUI).
5. `HOME`/`XDG_CONFIG_HOME` unset → config path resolves safely, app still runs (Task 3 test).