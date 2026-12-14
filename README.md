<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="logos/atomicx-logo-on-dark.svg">
    <img alt="AtomicX" src="logos/atomicx-logo-on-light.svg" width="420">
  </picture>
</p>

<p align="center"><b>Cooperative multithreading in C++11, from an Arduino Nano to your desktop.</b><br>
AVR · ESP8266 · ESP32 · STM32 · Linux · macOS</p>

AtomicX 2 runs many threads on one processor, each until it hands the
processor back by itself (`yield()`): nothing interrupts it. A thread is an
ordinary object: derive a class from `ax::thread_item`, write its `run()`, and
construct it with an `ax::thread_context`; constructing it registers the
thread, destroying it removes it. It is a prototype (`2.0.0.proto`); see
[spec.md](spec.md) for what is built and what is not.

Initial

Arduino test

for nano:
arduino-cli compile --upload  --fqbn arduino:avr:nano --programmer usbasp simple


## Run on the emulator: Nano, Mega, Zero, Due, Blue Pill

[arduinoEmu](https://github.com/solariun/arduinoEmu) is linked as a git submodule in `arduinoEmu/`. Every `make` updates it, and the Graphicx submodule inside it, to the commits this repository records (`git submodule update --init --recursive`); `make UPDATE=0` leaves them as they are. `make` (the default target) also builds the emulator and its debugger `edb`, so a fresh clone needs only:

```bash
git clone https://github.com/solariun/atomicx2.git && cd atomicx2
./config.sh    # everything, once per machine (safe to run again): see below
```

or by hand, when arduino-cli and the cores are already there:

```bash
git clone https://github.com/solariun/atomicx2.git && cd atomicx2
make           # sync + init + update the submodules, build the demo, arduinoemu and edb
make vscode    # once per machine: the VS Code extension for edb (debug type 'edb'), then restart VS Code
```

`./config.sh` installs and builds everything, on macOS or Debian/Ubuntu:

| Step | What |
|---|---|
| host tools | git, make, a C++11 compiler (macOS: the Xcode command line tools; Linux: `build-essential` through apt) |
| arduino-cli | Homebrew on macOS, else the official installer into `~/.local/bin` |
| board cores, pinned | `arduino:avr@1.8.7` (Nano, Mega), `arduino:samd@1.8.14` (Zero), `arduino:sam@1.6.12` (Due), `STMicroelectronics:stm32@3.1.0` (Blue Pill); `--esp8266` adds the ESP8266 core for `make nodemcu` |
| build | `make`: submodules (sync, init, update), the demo, `arduinoemu`, `edb` (`--no-build` skips) |
| VS Code | `make vscode`, the edb extension (`--no-vscode` skips) |

What is installed at the pinned version is skipped. Board Manager URLs are passed on the command only, so the arduino-cli configuration is left alone. A core version can be overridden: `CORE_STM32=STMicroelectronics:stm32@3.1.0 ./config.sh`. Download sizes on macOS arm64 (2026-12-14): the STM32 core and its tools 363 MB (gcc 278 MB of it).

VS Code saying *"Configured debug type 'edb' is not supported"* means `make vscode` has not been run on that machine.

Every target exists for each board: `nano`, `mega`, `zero` (Arduino Zero, Cortex-M0+), `due` (Arduino Due, Cortex-M3) and `bluepill` (Blue Pill, STM32F103C8, Cortex-M3); `make help` names them all, board by board.

```bash
make zero_bin                 # compile arduino/simple for the Zero into arduino/bin/zero (.elf .hex .bin)
make zeroemu                  # compile and run it in the emulator's TUI
make dueemu_headless SECS=3   # no UI: 3 simulated seconds on the Due, serial output to stdout
make bluepillemu              # the Blue Pill (STM32duino core): PC13 LED, Serial on PA9/PA10
make nanoemu_serial           # no UI, real time: serial on stdout, what you type goes to the sketch; Ctrl-C stops
make megaemu SKETCH=other     # use arduino/other instead of arduino/simple
make nanoemu BREAK=simple.ino:56   # stop at a line (or a function, or 0xADDR)
make nanoemu EMU_OPTS="--ram 8K"   # test with 8 KB of RAM instead of 2 KB (the MEMORY panel shows use live)
make test_emu                 # every board headless for 1 s: all six threads must run, no fault
```

```mermaid
flowchart LR
  S["arduino/simple"] -->|"make zero_bin<br/>(arduino-cli, FQBN of the board)"| B["arduino/bin/zero/simple.ino.elf"]
  B -->|"make zeroemu / _headless / _serial"| E["arduinoEmu<br/>(the .elf names the board)"]
  E --> T["make test_emu: start, 6 threads, no fault"]
```

`./config.sh` installs every core. The Blue Pill's FQBN carries `dbg=enable_sym`: STM32duino adds `-g` only from that menu, and without it the debuggers have no source lines or variables (A32).

### Debug the sketch: edb, gdb, lldb, VS Code

arduinoEmu comes with **edb**, a debugger with gdb's commands, which also serves the GDB remote protocol. So the
sketch can be debugged on any emulated board, from the terminal or from VS Code, with no board and no probe
([edb's guide](https://github.com/solariun/arduinoEmu#debug-with-edb-vs-code-or-gdb)).

```bash
make zeroedb BREAK=simple.ino:71    # edb in this terminal: run, bt, next, p _counter, help ...
make duegdbserver                   # a GDB server on 127.0.0.1:3333 (GDB_PORT=...) for gdb, lldb or an IDE
make nano_bin DEBUG_BUILD=1         # -Og: locals readable (the default build is -Os)
```

```bash
# with a server running (make <board>gdbserver), in another terminal:
~/Library/Arduino15/packages/arduino/tools/arm-none-eabi-gcc/7-2017q4/bin/arm-none-eabi-gdb \
    arduino/bin/zero/simple.ino.elf -ex "target remote :3333"          # Zero, Due, Blue Pill (avr-gdb for Nano, Mega)
lldb arduino/bin/zero/simple.ino.elf -o "gdb-remote 3333"               # Zero, Due, Blue Pill
```

**In VS Code:** open this folder, Run and Debug (Cmd/Ctrl+Shift+D), pick a configuration from
`.vscode/launch.json`, F5. Each one compiles the sketch first.

| Configuration | Extension | Nano | Mega | Zero | Due | Blue Pill |
|---|---|---|---|---|---|---|
| `edb: <board>` | arduinoEmu's: `make -C arduinoEmu vscode`, then restart VS Code | ✓ | ✓ | ✓ | ✓ | ✓ |
| `gdb: <board>` | Microsoft C/C++ (`ms-vscode.cpptools`) | avr-gdb | avr-gdb | arm-none-eabi-gdb | arm-none-eabi-gdb | arm-none-eabi-gdb |
| `lldb: <board>` | CodeLLDB (`vadimcn.vscode-lldb`) | – | – | ✓ | ✓ | ✓ |

arm-none-eabi-gdb comes with the Arduino SAMD / SAM cores and with the STM32 core (gdb 15), and the configurations
point at them. avr-gdb does not:
`brew tap osx-cross/avr && brew install avr-gdb`, or `apt install gdb-avr`. lldb has no AVR support.

```mermaid
flowchart LR
  F5["F5 in VS Code"] --> B["make board_bin<br/>(arduino/bin/board/simple.ino.elf)"]
  B --> E["edb: VS Code runs edb --dap"]
  B --> G["gdb: cppdbg starts edb --gdb :3333<br/>and stops it with the session"]
  B -.-> S["lldb: make boardgdbserver<br/>edb --gdb :3333 (stays running)"]
  S --> L["lldb (CodeLLDB)"]
```

The `gdb:` configurations start edb themselves, so a background task never decides whether the session starts
(VS Code would ask "Errors exist after running preLaunchTask" whenever any file has an IntelliSense error).
CodeLLDB cannot start a server, so the `lldb:` configurations still use `make <board>gdbserver`, which keeps
running between sessions: Terminal > Terminate Task stops it.

A breakpoint in a thread's `run()` stops in that thread, and the call stack shows `MyThreadItem::run ←
ax::thread_context::start`; its members (`_counter`) can be read and changed by name.

The emulator runs the `.elf`, so it shows the source line being executed, the current function and the values of the globals used on that line.

On Apple Silicon without Rosetta, install the native compiler from [arduino-avr-arm64](https://github.com/solariun/arduino-avr-arm64) so arduino-cli can build.

## Logo

![The AtomicX logo set](logos/atomicx-logo-sheet.png)

The name, with the mark on its right: four threads (rows) over four turns
(columns); in each turn one thread runs (lit) and the others wait (faint).
That is cooperative scheduling. The logo follows the same rules as
[Graphicx](https://github.com/solariun/Graphicx)'s. Everything is in
[`logos/`](logos); every SVG is outlined (no font needed), every PNG is
rendered from its SVG.

| File | Use it for |
|------|------------|
| `atomicx-logo-on-dark.svg` / `.png` | the logo on dark backgrounds (light text) |
| `atomicx-logo-on-light.svg` / `.png` | the logo on light backgrounds (dark text) |
| `atomicx-logo-mono-white.svg` / `-mono-black` | one color, or over photos and gradients |
| `atomicx-stacked-on-dark.svg` / `-on-light` | square-ish spaces: the mark above the name |
| `atomicx-mark.svg` / `.png` | the mark alone, transparent |
| `atomicx-icon-dark.svg` / `-light` (1024 px PNG) | avatars and app icons: the mark on a rounded tile |
| `favicon.svg`, `favicon-32.png`, `favicon-64.png` | web pages |
| `atomicx-banner-dark.png` / `-light` (1280 x 640) | GitHub's social preview, posts and slides |
| `atomicx-logo.ans` | the logo as truecolor terminal text: `cat logos/atomicx-logo.ans` |
| `atomicx-logo.txt` | the same in plain ASCII (serial consoles, source comments) |
| `atomicx-logo-sheet.png` | every option and the palette on one page |

**Rules:** keep the grid 4 x 4 with the lit squares on the diagonal, in the
order and colors given; keep clear space of one square around the logo; use
the mono versions only where color is not possible. **Colors:** turns
`#10E0B0` `#06B6D4` `#3B82F6` `#8B5CF6`, waiting squares the text color at
16 %; text `#F4F1EA` on dark, `#121216` on light; background `#0E0E12` /
`#F7F5F0`. The name is set in [Inter Display](https://rsms.me/inter/)
SemiBold (SIL Open Font License 1.1), converted to outlines; the font itself is
not part of this repository.

```
                                                  ...                         :--:.............
                 --:                              +@%.                        =**=.:::.:::.:::.
         ...     #@*      ...         ..    ...   .-:     ...                 .::..:::.........
      :*%%%%#+.+%%@%%# :+%%@%#+. -%%=#%@%+-#%@%*: =%%  -*%@%%#=.:#%+. -%%=.   .::.-++=.:::.:::.
     .**=. .#@*..#@*..-%@=..:*@%:-@@+..-%@#:.:#@# =@% =@%-..:#%+ .*@*+%#:     .....:::.::......
      :+*###%@#  #@*  *@#    .@@=-@@.   %@=   +@% =@% %@*         .+@@#.      .::..:::.===.:::.
     -@@=...#@#  #@*  =@%:   -@@--@@.   %@=   +@% =@% *@#.  .=+= .=%%#@*.     .........---.....
     :#@#++#%@#  +@%*+.+%%**#%%= -@@.   %@=   +@% =@% .*%%**#@#::#@*..+%%-    .::..:::.:::.===:
      .:---.:-:   .--:  .:-=-:.  .--.   --:   :-- :--   .-==-:  :--.   :--.   .............---.
```

(`logos/atomicx-logo.txt`, made with Graphicx's `gfx-convert -s ascii -w 100`.)
