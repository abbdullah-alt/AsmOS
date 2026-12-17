# AsmOS — 16-Bit Bare-Metal x86 Micro-OS in Pure Assembly

**AsmOS** is a real, bootable 16-bit Real-Mode x86 operating system written **100% in NASM x86 Assembly** — no C, no DOS, no external libraries. It boots directly from BIOS on QEMU, VirtualBox, or Bochs, provides a custom `INT 80h` syscall API, dynamically loads binary programs from floppy disk sectors into a dedicated 64 KB app segment, and ships with a **Hybrid TUI + CLI Shell**, 4 built-in system utilities, and 4 loadable games & graphical apps.

![AsmOS VGA Mode 13h Desktop Launcher running in QEMU](docs/screenshots/asmos-tui.png)

---

## Features

### OS Core & Architecture
- **Custom 512-byte Stage 1 Bootloader (`boot/boot.asm`)**: LBA-to-CHS BIOS `INT 13h` disk loader with retry handling that boots the 16 KB kernel into `0x1000:0x0000`.
- **Two-Segment Memory Model**: Kernel executes in segment `0x1000` (16 KB); loadable `.bin` apps are read on demand from floppy sectors into segment `0x2000` (64 KB) and return cleanly via `retf`.
- **Custom `INT 80h` Syscall Interface**: Installed directly into the Interrupt Vector Table (`0x0000:0x0200`) for screen I/O, keyboard polling, PIT PC Speaker audio, RTC clock, LFSR PRNG, and VGA Mode 13h switching.
- **Hybrid Interface**:
  - **VGA Mode 13h Graphical Desktop**: 320×200 custom-palette dark desktop with 8 pixel-art icon cards, live BIOS RTC taskbar clock, and bottom inspector dock.
  - **Interactive CLI Shell**: Press `Tab` (or type `menu`) to toggle seamlessly between TUI and CLI (`help`, `ls`, `clear`, `reboot`, plus direct app/utility commands).

### Built-in System Utilities (Kernel)
| Command | Description |
| :--- | :--- |
| `sysinfo` | Queries `CPUID`, BIOS `INT 12h` (base RAM), `INT 11h` (hardware flags), and displays the live memory segment layout. |
| `hexdump` | Interactive `SEG:OFF` live RAM Hex + ASCII memory inspector with quick-jump presets (`1` IVT, `2` Bootloader, `3` Kernel, `4` App Slot, `5` BIOS). |
| `clock` | Large 5×5 ASCII-art live digital clock & date decoded from the BIOS Real-Time Clock (`INT 1Ah`). |
| `piano` | Playable on-screen PC Speaker Piano & 8-bit synth driving PIT Channel 2 (`ports 0x43/0x42/0x61`) with octave switching and a demo melody. |

### Loadable Disk Applications (`0x2000:0x0000`)
| Command | LBA | Description |
| :--- | :---: | :--- |
| `snake` | 33 | Classic 80×25 arcade Snake with ring-buffer body, random food spawning, best score tracking, and PC Speaker SFX. |
| `bricks` | 49 | Multi-row colored Brick Breaker with real-time paddle/ball physics, 3 lives, and pitch-scaled brick break SFX. |
| `sort` | 65 | **VGA Mode 13h (320×200)** Sorting Algorithm Visualizer (**Bubble, Insertion, Selection, Merge Sort**) with AUTO (80 bars) / STEP (16 bars) modes and live PC Speaker pitch mapped to bar height. |
| `ray3d` | 81 | **VGA Mode 13h First-Person 3D Raycaster Maze** (Wolfenstein-style) using 8.8 fixed-point math, a 256-entry signed sin/cos lookup table, distance-shaded walls, and a toggleable 2D mini-map. |

---

## Memory & Floppy Image Layout (`build/asmos.img`)

| Sectors (LBA) | Budget | Component | Load Segment |
| :--- | :---: | :--- | :---: |
| `0` | 512 B | Stage 1 Bootloader (`boot.bin`) | `0x0000:0x7C00` |
| `1 – 32` | 16 KB | Kernel + Drivers + Shell + Utils (`kernel.bin`) | `0x1000:0x0000` |
| `33 – 48` | 8 KB | Snake (`snake.bin`) | `0x2000:0x0000` |
| `49 – 64` | 8 KB | Brick Breaker (`bricks.bin`) | `0x2000:0x0000` |
| `65 – 80` | 8 KB | Sorting Visualizer (`sortviz.bin`) | `0x2000:0x0000` |
| `81 – 112` | 16 KB | 3D Raycaster Maze (`ray3d.bin`) | `0x2000:0x0000` |

---

## Build & Run (Windows)

### Prerequisites
- [NASM](https://www.nasm.us/) (`winget install NASM.NASM`)
- [QEMU](https://www.qemu.org/) (`winget install SoftwareFreedomConservancy.QEMU`)

### Assemble & Boot
```powershell
# Assemble all modules and pack build/asmos.img (1.44 MB floppy image)
.\build.ps1

# Boot AsmOS in QEMU with PC Speaker audio enabled
.\run.ps1
```

---

## Project Structure
```text
AsmOS/
├── boot/
│   └── boot.asm              # 512-byte Stage 1 bootloader
├── include/
│   └── syscalls.inc          # Shared INT 80h syscall & scancode constants
├── kernel/
│   ├── kernel.asm            # Kernel entry, boot splash, subsystem includes
│   ├── syscall.asm           # INT 80h IVT installer & dispatcher
│   ├── drivers/
│   │   ├── video_text.asm    # Direct 0xB800 VGA text & Mode 13h switcher
│   │   ├── video_gfx.asm     # VGA Mode 13h graphics, custom DAC palette & BIOS 8x8 font
│   │   ├── keyboard.asm      # BIOS INT 16h polling & line editor
│   │   ├── pit_sound.asm     # PIT Channel 2 PC Speaker, timer & LFSR PRNG
│   │   └── disk.asm          # LBA-to-CHS INT 13h floppy sector loader
│   ├── shell/
│   │   └── shell.asm         # Hybrid TUI App Launcher + CLI Shell + Loader
│   └── utils/
│       ├── sysinfo.asm       # CPUID, INT 12h RAM & memory map utility
│       ├── hexdump.asm       # Interactive SEG:OFF Hex + ASCII RAM viewer
│       ├── clock.asm         # Big 5x5 ASCII BIOS RTC live clock
│       └── piano.asm         # PC Speaker Piano & chiptune synth
├── apps/
│   ├── snake.asm             # Loadable Snake arcade game
│   ├── bricks.asm            # Loadable Brick Breaker arcade game
│   ├── sortviz.asm           # VGA Mode 13h Sorting Visualizer + Audio
│   └── ray3d.asm             # VGA Mode 13h 3D Raycaster Maze Engine
├── build.ps1                 # NASM assembler & floppy image packager
└── run.ps1                   # QEMU launcher with PC Speaker audio
```
