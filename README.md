<p align="center">
  <img src="assets/banner.jpeg" alt="BloodHound Banner" width="760" />
</p>

<h1 align="center">🩸 bloodhound <code>v0.1.0</code></h1>

<p align="center">
  <strong>Sniffing out disk bloat and bleeding your Linux filesystem dry of junk.</strong><br/>
  A fast junk cleaner, disk space monitor, and interactive filesystem mapper written in <strong>Blood</strong> with <a href="vendor/batatui/README.md">batatui</a> (yes, a bat-themed TUI built in Blood—we're fully committed to the bit).
</p>

---

## Why BloodHound?

Your Linux drive is clogging up with ancient logs, forgotten caches, and mysterious gigabytes that refuse to explain themselves. **BloodHound** sinks its fangs into your storage, tracks down every last megabyte of digital cholesterol, and lets you drain the bloat—all from a snappy terminal UI.

## What It Sinks Its Teeth Into

- 🧹 **Junk Cleanup Scanner (`[1] Cleanup`)** — Unleash the hound in parallel (with scoped tasks) to sniff out systemd journal logs, rotated `/var/log` archives, user trash, thumbnails, `~/.cache`, APT/DNF/Pacman caches, crash dumps, `/var/tmp`, and package-manager crate caches. Consider it a much-needed bloodletting for your SSD.
- 💓 **Disk Space Monitor (`[2] Disk & FS Map`)** — Checks your system's vitals via `/proc/mounts` and `statvfs`. Displays mounted filesystems, device names, filesystem types, used/available/total capacity, color-coded usage bars, and inode utilization so you can spot clogged arteries at a glance.
- 🗺️ **Interactive Filesystem Space Map & Treemap** — Maps directory trees in parallel without wandering across filesystem borders or double-counting hardlinks. Comes with proportional distribution bars, a live 2D visual treemap, and snappy keyboard drill-down (`Enter`/`→` to dive deeper, `Backspace`/`←` to retreat).
- ⚡ **CLI Modes (No TUI, All Bite)** — Need answers fast without opening the full interface? Run `--report`, `--disks`, or `--map <PATH>` for instant, non-interactive terminal output.

## What You'll Need

- A **Linux** environment
- **Blood toolchain `0.0.22+`** (ships with the vendored `batatui` TUI framework—no extra transfusion required)

## Build & Run

Compile from source and let it loose:

```bash
blood build -o bloodhound
./bloodhound
```

### CLI Options

Want to keep it on a leash or skip straight to the good stuff?

```bash
# Start in safe dry-run mode (all bark, no bite—zero files deleted)
./bloodhound --dry-run

# Jump straight into the Disk & FS Map tab
./bloodhound --start-map

# Print quick non-interactive reports
./bloodhound --report
./bloodhound --disks
./bloodhound --map ~/.cache

# Customize systemd journal retention size (default: 50M)
sudo ./bloodhound --journal-keep 100M

```

## Keybindings

| Key | Action |
| --- | --- |
| `1` / `2` | Switch between **Cleanup** and **Disk & FS Map** tabs |
| `↑` / `↓` or `k` / `j` | Navigate list / table |
| `Tab` | Switch focus between panes |
| `Space` / `a` | Toggle target / select all *(Cleanup tab)* |
| `d` / `c` | Toggle Dry-Run / start cleanup *(Cleanup tab)* |
| `Enter` / `→` / `l` | Drill into directory or map selected mount *(Disk & FS Map tab)* |
| `Backspace` / `←` / `h` | Navigate to parent directory *(Disk & FS Map tab)* |
| `H` | Jump filesystem map to `$HOME` |
| `r` | Rescan / refresh |
| `q` or `Ctrl+C` | Quit |

