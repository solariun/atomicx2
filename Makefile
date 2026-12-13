#//               GNU GENERAL PUBLIC LICENSE
#//                Version 3, 29 June 2007
#//
#//Copyright (C) 2007 Free Software Foundation, Inc. <https://fsf.org/>
#//Everyone is permitted to copy and distribute verbatim copies
#//of this license document, but changing it is not allowed.
#//
#//Preamble
#//
#//The GNU General Public License is a free, copyleft license for
#//software and other kinds of works.
#//
#//The licenses for most software and other practical works are designed
#//to take away your freedom to share and change the works.  By contrast,
#//the GNU General Public License is intended to guarantee your freedom to
#//share and change all versions of a program--to make sure it remains free
#//software for all its users.  We, the Free Software Foundation, use the
#//GNU General Public License for most of our software; it applies also to
#//any other work released this way by its authors.  You can apply it to
#//your programs, too.
#//
#// See LICENSE file for the complete information

# Submodules (arduinoEmu, and its own Graphicx): every `make` first syncs and
# updates them recursively to the commits this repository records;
# `make UPDATE=0` leaves them as they are (offline, or a submodule being
# worked on).  A failed update (offline) warns and builds with what is there.
UPDATE ?= 1
ifeq ($(UPDATE),1)
ifneq ($(wildcard .git),)
SUBMODULES_UPDATED := $(shell git submodule sync --recursive >/dev/null 2>&1; git submodule update --init --recursive >/dev/null 2>&1 || echo "warning: git submodule update failed (offline?); building with the submodules as they are; UPDATE=0 skips this" >&2)
endif
endif

# The arduinoEmu submodule's tools; defined before `build`, whose prerequisites use them (A30)
EMU_DIR     = arduinoEmu
EMU         = $(EMU_DIR)/arduinoemu
EDB         = $(EMU_DIR)/edb

# define the C compiler to use
CC = g++

# define any compile-time flags
#CFLAGS = -Ofast -Wall -g --std=c++11 -Wall -Wextra -Werror
CFLAGS = -O0 -Wall --std=c++11 -Wall -Wextra -Werror

# SYMBOLS=1 adds debug symbols (-g); make debug always sets it
CFLAGS += $(if $(filter 1,$(SYMBOLS)),-g)

# TRACE=1 turns TRACE() on (-DTRACE_ON) for the native build; off by default. Arduino has no trace: atomicx.cpp ignores TRACE_ON there
TRACE_FLAGS = $(if $(filter 1,$(TRACE)),-DTRACE_ON)
CFLAGS += $(TRACE_FLAGS)

# define the directory for atomicx
ifndef CPX_DIR
	CPX_DIR=./atomicx
endif

# define any directories containing header files other than /usr/include
INCLUDES = -I$(CPX_DIR)

# define library paths in addition to /usr/lib
# LFLAGS = -L/home/newhall/lib  -L../lib

# define any libraries to link into executable
# LIBS = -lmylib -lm

# define the C source files
SRCS = $(wildcard *.cpp) $(wildcard $(CPX_DIR)/*.cpp)

# define the C object files
OBJS = $(SRCS:.cpp=.o)

# define the executable file
MAIN = bin/demo_atomix.bin

.PHONY: depend clean help

# Default target: the demo, and the submodule's emulator and edb (A30) for the emulator
# targets and the VS Code configurations
build: clean $(MAIN) $(EMU)

# Help message
help:
	@echo "Makefile Usage:"
	@echo "  make build                - Build the executable file 'bin/demo_atomix.bin', and arduinoEmu's arduinoemu and edb"
	@echo "  make build SYMBOLS=1      - The same, with debug symbols (-g)"
	@echo "  make build TRACE=1        - The same, with TRACE() output; TRACE=1 also works with run and debug"
	@echo "  make clean                - Remove all .o and executable files"
	@echo "  make debug                - Build and debug the executable file 'bin/demo_atomix.bin' using lldb"
	@echo "  make run                  - Build and run the executable file 'bin/demo_atomix.bin'"
	@echo "  make install_arduino_cli  - Install Arduino CLI and necessary cores"
	@echo "  make nano_flash           - Compile and upload code to Arduino Nano"
	@echo "  make nano                 - Compile and upload code to Arduino Nano using serial use SOURCE=/dev/ttyUSB#"
	@echo "  make bootloader_nano      - Burn bootloader to Arduino Nano"
	@echo "  Emulator targets (arduinoEmu), one set per board:"
	@$(foreach b,$(EMU_BOARDS),printf "    %-5s %-40s make %-9s make %-9s make %-18s make %-16s make %-9s make %s\n" "$(b)" "$(NAME_$(b))" "$(b)_bin" "$(b)emu" "$(b)emu_headless" "$(b)emu_serial" "$(b)edb" "$(b)gdbserver";)
	@echo "  make <board>_bin           - Compile arduino/$(SKETCH) into arduino/bin/<board> (.elf .hex .bin)"
	@echo "  make <board>emu            - Compile and run it in the emulator's TUI; BREAK=simple.ino:56 stops there (function | file:line | 0xADDR)"
	@echo "  make <board>emu_headless   - No UI: SECS=$(SECS) simulated seconds, serial to stdout"
	@echo "  make <board>emu_serial     - No UI, real time: serial on stdout, typing goes to the sketch (Ctrl-C stops)"
	@echo "  make <board>edb            - Debug it with edb (gdb's commands) in this terminal; BREAK= works here too"
	@echo "  make <board>gdbserver      - A GDB server on 127.0.0.1:GDB_PORT ($(GDB_PORT)) for gdb, lldb, VS Code (.vscode/launch.json)"
	@echo "  make <board>... DEBUG_BUILD=1 - Compile with -Og (--optimize-for-debug): variables readable in a debugger"
	@echo "  make vscode               - Install the VS Code extension for edb (debug type 'edb'); once per machine, then restart VS Code"
	@echo "  make test_emu             - Every board headless for TEST_SECS=$(TEST_SECS) s: all six threads must run, no fault"
	@echo "  make nodemcu              - Compile and upload code to NodeMCU ESP8266"
	@echo "  make ... UPDATE=0         - Any target without first updating the submodules (git submodule sync, then update --init --recursive)"
	@echo "  make depend               - Generate dependencies using makedepend"
	@echo "  make document             - Generate documentation using Doxygen"

# Target to build and debug the executable
debug: SYMBOLS = 1
debug: clean $(MAIN)
	@echo  Debugging AtomicX binary $(MAIN)
	lldb ./$(MAIN)

# Target to build and run the executable
run: clean $(MAIN)
	@echo  Running AtomicX binary $(MAIN)
	./$(MAIN)

# Rule to link object files and create the executable
$(MAIN): $(OBJS)
	@mkdir -p $(dir $(MAIN))
	$(CC) $(CFLAGS) $(INCLUDES) -o $(MAIN) $(OBJS) $(LFLAGS) $(LIBS)

SOURCE ?= /dev/cu.usbserial-1120

# Target to install Arduino CLI and necessary cores
install_arduino_cli:
	brew install arduino-cli
	# Initialize arduino-cli
	arduino-cli config add board_manager.additional_urls https://arduino.esp8266.com/stable/package_esp8266com_index.json  
	arduino-cli config add board_manager.additional_urls https://github.com/stm32duino/BoardManagerFiles/raw/main/package_stmicroelectronics_index.json
	arduino-cli core update-index
	# Install arduino core avr sam esp8266 esp32 stm32
	arduino-cli core install arduino:avr arduino:sam arduino:esp32 arduino:mbed esp8266:esp8266 esp32:esp32 STMicroelectronics:stm32

# Target to compile and upload code to Arduino Nano
nano_flash:
	arduino-cli compile --upload --fqbn arduino:avr:nano --programmer usbasp arduino/simple

nano:
	arduino-cli compile --upload --fqbn arduino:avr:nano --port "$(SOURCE)" arduino/simple
	

bootloader_nano:
	arduino-cli burn-bootloader -b arduino:avr:nano -P usbasp

# ---- arduinoEmu: Nano, Mega, Zero and Due emulator (submodule ./arduinoEmu, A27) ----
SKETCH     ?= simple
BIN_DIR     = arduino/bin
GDB_PORT   ?= 3333
# DEBUG_BUILD=1: compile with -Og (arduino-cli --optimize-for-debug), so locals are not <optimized out> in a debugger
ARDUINO_OPTS = $(if $(filter 1,$(DEBUG_BUILD)),--optimize-for-debug)
SECS       ?= 5
TEST_SECS  ?= 1
TEST_THREADS = 6

# The boards, their arduino-cli FQBNs and names; a new board is one more name, FQBN and NAME
EMU_BOARDS  = nano mega zero due
FQBN_nano   = arduino:avr:nano
FQBN_mega   = arduino:avr:mega:cpu=atmega2560
FQBN_zero   = arduino:samd:arduino_zero_native
FQBN_due    = arduino:sam:arduino_due_x
NAME_nano   = Arduino Nano (ATmega328P)
NAME_mega   = Arduino Mega 2560 (ATmega2560)
NAME_zero   = Arduino Zero (ATSAMD21G18A, Cortex-M0+)
NAME_due    = Arduino Due (ATSAM3X8E, Cortex-M3)
# Not here: the ATtiny2313 (2 KB flash, 128 B RAM: the sketch needs 7 KB / 272 B on the Nano, A27)

# BREAK=where: breakpoint(s): function | file:line | 0xADDR, e.g. BREAK=simple.ino:56
EMU_ARGS  = $(foreach b,$(BREAK),-b $(b))
# EMU_OPTS: other arduinoEmu options, e.g. EMU_OPTS="--ram 8K" to give the Nano more RAM (or --flash 64K)
EMU_ARGS += $(EMU_OPTS)
# the same breakpoints for edb, as commands run at start
EDB_ARGS  = $(foreach b,$(BREAK),-ex "break $(b)")

# Build the emulator and edb from the submodule (already updated above); its own
# Makefile decides what to rebuild (UPDATE=0: the submodules are done).
$(EMU):
	$(MAKE) -C $(EMU_DIR) UPDATE=0

# VS Code: install the extension that registers the "edb" debug type, pointing at this clone's edb.
# Once per machine (and again if this clone moves), then restart VS Code.
vscode:
	$(MAKE) -C $(EMU_DIR) UPDATE=0 vscode

# $(1) = board. <board>_bin compiles into arduino/bin/<board>/ (every core names its output $(SKETCH).ino.*).
# AVR: arduino-cli writes a .bin with the bootloader only, so the plain image is made from the .hex with its
# avr-objcopy; the ARM cores write their own .bin.
define emu_board
$(1)_bin:
	@mkdir -p $(BIN_DIR)/$(1)
	arduino-cli compile --fqbn $(FQBN_$(1)) $(ARDUINO_OPTS) --output-dir $(BIN_DIR)/$(1) arduino/$(SKETCH)
	@case "$(FQBN_$(1))" in arduino:avr:*) \
		objcopy="$$$$(arduino-cli compile --fqbn $(FQBN_$(1)) --show-properties arduino/$(SKETCH) 2>/dev/null \
			| sed -n 's/^compiler.path=//p')avr-objcopy"; \
		if "$$$$objcopy" --version >/dev/null 2>&1; then \
			"$$$$objcopy" -I ihex -O binary $(BIN_DIR)/$(1)/$(SKETCH).ino.hex $(BIN_DIR)/$(1)/$(SKETCH).ino.bin; \
		else echo "note: avr-objcopy not runnable, skipping $(SKETCH).ino.bin (the .hex works too)"; fi;; \
	esac
	@ls -1 $(BIN_DIR)/$(1)

# runs the .elf: the board comes from it, and its debug symbols give the source view and the variables
$(1)emu: $(1)_bin $(EMU)
	./$(EMU) $(EMU_ARGS) $(BIN_DIR)/$(1)/$(SKETCH).ino.elf

$(1)emu_headless: $(1)_bin $(EMU)
	./$(EMU) $(EMU_ARGS) -H $(SECS) $(BIN_DIR)/$(1)/$(SKETCH).ino.elf

# no TUI, real time: serial output on stdout, typed lines go to the sketch; Ctrl-C stops
$(1)emu_serial: $(1)_bin $(EMU)
	./$(EMU) $(EMU_ARGS) --serial $(BIN_DIR)/$(1)/$(SKETCH).ino.elf

# edb: the emulator's gdb-like debugger in this terminal (help lists the commands); BREAK= sets breakpoints
$(1)edb: $(1)_bin $(EMU)
	./$(EDB) $(EDB_ARGS) $(BIN_DIR)/$(1)/$(SKETCH).ino.elf

# a GDB server on 127.0.0.1:$(GDB_PORT) for gdb, lldb, VS Code (.vscode/launch.json) and other IDEs
$(1)gdbserver: $(1)_bin $(EMU)
	./$(EDB) --gdb $(GDB_PORT) $(BIN_DIR)/$(1)/$(SKETCH).ino.elf

.PHONY: $(1)_bin $(1)emu $(1)emu_headless $(1)emu_serial $(1)edb $(1)gdbserver
endef
$(foreach b,$(EMU_BOARDS),$(eval $(call emu_board,$(b))))

# Every board headless: a board passes when the context started, all $(TEST_THREADS) threads printed a counter,
# and the emulator reported no fault (A27)
test_emu: $(addsuffix _bin,$(EMU_BOARDS)) $(EMU)
	@fail=0; for b in $(EMU_BOARDS); do \
		out=$(BIN_DIR)/$$b/emu_out.txt; stats=$(BIN_DIR)/$$b/emu_stats.txt; \
		./$(EMU) -H $(TEST_SECS) $(BIN_DIR)/$$b/$(SKETCH).ino.elf > $$out 2> $$stats; \
		threads=$$(grep -o 'address: 0x[0-9A-F]* with counter' $$out | sort -u | wc -l | tr -d ' '); \
		lines=$$(grep -c 'with counter' $$out); \
		if grep -q 'Starting thread context' $$out && [ $$threads -eq $(TEST_THREADS) ] && ! grep -qi 'fault' $$stats; then \
			echo "PASS  $$b: $$threads threads, $$lines counter lines in $(TEST_SECS) s"; \
		else echo "FAIL  $$b: $$threads threads, $$lines counter lines (see $$out, $$stats)"; fail=1; fi; \
	done; exit $$fail

.PHONY: $(EMU) test_emu vscode

# Target to compile and upload code to NodeMCU ESP8266
nodemcu:
	arduino-cli compile --upload --fqbn esp8266:esp8266:nodemcu arduino/simple

# Rule to compile .cpp files into .o files
.cpp.o:
	$(CC) $(CFLAGS) $(INCLUDES) -c $<  -o $@

# Target to clean up generated files
clean:
	$(RM) $(OBJS) *~ $(MAIN)

# Target to generate dependencies
depend: $(SRCS)
	makedepend $(INCLUDES) $^

# Target to generate documentation
document:
	@echo  AtomicX Generating documents
	Doxygen

# Print information about CPX_DIR and SRCS
$(info CPX_DIR:$(CPX_DIR))
$(info SRCS:$(SRCS))

# DO NOT DELETE THIS LINE -- make depend needs it
