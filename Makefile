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

# Submodules (nanoemu, and its own Graphicx): every `make` first syncs and
# updates them recursively to the commits this repository records;
# `make UPDATE=0` leaves them as they are (offline, or a submodule being
# worked on).  A failed update (offline) warns and builds with what is there.
UPDATE ?= 1
ifeq ($(UPDATE),1)
ifneq ($(wildcard .git),)
SUBMODULES_UPDATED := $(shell git submodule sync --recursive >/dev/null 2>&1; git submodule update --init --recursive >/dev/null 2>&1 || echo "warning: git submodule update failed (offline?); building with the submodules as they are; UPDATE=0 skips this" >&2)
endif
endif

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

# Default target to build the executable
build: clean $(MAIN)

# Help message
help:
	@echo "Makefile Usage:"
	@echo "  make build                - Build the executable file 'bin/demo_atomix.bin'"
	@echo "  make build SYMBOLS=1      - The same, with debug symbols (-g)"
	@echo "  make build TRACE=1        - The same, with TRACE() output; TRACE=1 also works with run and debug"
	@echo "  make clean                - Remove all .o and executable files"
	@echo "  make debug                - Build and debug the executable file 'bin/demo_atomix.bin' using lldb"
	@echo "  make run                  - Build and run the executable file 'bin/demo_atomix.bin'"
	@echo "  make install_arduino_cli  - Install Arduino CLI and necessary cores"
	@echo "  make nano_flash           - Compile and upload code to Arduino Nano"
	@echo "  make nano                 - Compile and upload code to Arduino Nano using serial use SOURCE=/dev/ttyUSB#"
	@echo "  make bootloader_nano      - Burn bootloader to Arduino Nano"
	@echo "  make nano_bin             - Compile arduino/$(SKETCH) for the Nano into arduino/bin (.hex .bin .elf)"
	@echo "  make nanoemu              - Compile and run it in the nanoemu emulator (TUI, with debug symbols)"
	@echo "  make nanoemu BREAK=simple.ino:56 - The same, stopping at a breakpoint (function | file:line | 0xADDR)"
	@echo "  make nanoemu_headless     - The same without UI: run SECS=$(SECS) simulated seconds, serial to stdout"
	@echo "  make nanoemu_serial       - Run it in real time with no UI: serial on stdout, typing goes to the sketch (Ctrl-C stops)"
	@echo "  make nodemcu              - Compile and upload code to NodeMCU ESP8266"
	@echo "  make ... UPDATE=0         - Any target without first updating the submodules (git submodule update --init --recursive)"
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

# ---- nanoemu: Arduino Nano emulator (submodule ./nanoemu) ----
SKETCH      ?= simple
NANO_BIN    = arduino/bin
NANO_HEX    = $(NANO_BIN)/$(SKETCH).ino.hex
NANO_ELF    = $(NANO_BIN)/$(SKETCH).ino.elf
NANOEMU_DIR = nanoemu
NANOEMU     = $(NANOEMU_DIR)/nanoemu
SECS        ?= 5
# BREAK=where: breakpoint(s) for nanoemu: function | file:line | 0xADDR, e.g. BREAK=simple.ino:56
NANOEMU_ARGS = $(foreach b,$(BREAK),-b $(b))
# NANOEMU_OPTS: other nanoemu options, e.g. NANOEMU_OPTS="--ram 8K" to test with more RAM (or --flash 64K)
NANOEMU_ARGS += $(NANOEMU_OPTS)

# Compile the sketch with arduino-cli into arduino/bin (.hex, .bin, .elf, .eep, with_bootloader.*)
nano_bin:
	@mkdir -p $(NANO_BIN)
	arduino-cli compile --fqbn arduino:avr:nano --output-dir $(NANO_BIN) arduino/$(SKETCH)
	@# arduino-cli only emits a .bin with the bootloader; make the plain flash image with its avr-objcopy
	@objcopy="$$(arduino-cli compile --fqbn arduino:avr:nano --show-properties arduino/$(SKETCH) 2>/dev/null \
		| sed -n 's/^compiler.path=//p')avr-objcopy"; \
	if "$$objcopy" --version >/dev/null 2>&1; then \
		"$$objcopy" -I ihex -O binary $(NANO_HEX) $(NANO_BIN)/$(SKETCH).ino.bin; \
	else echo "note: avr-objcopy not runnable, skipping $(SKETCH).ino.bin (the .hex works too)"; fi
	@ls -1 $(NANO_BIN)

# Build the emulator from the submodule (already updated above); its own
# Makefile decides what to rebuild (UPDATE=0: the submodules are done).
$(NANOEMU):
	$(MAKE) -C $(NANOEMU_DIR) UPDATE=0

# runs the .elf: same code as the .hex plus debug symbols (source view, function names, variables)
nanoemu: nano_bin $(NANOEMU)
	./$(NANOEMU) $(NANOEMU_ARGS) $(NANO_ELF)

nanoemu_headless: nano_bin $(NANOEMU)
	./$(NANOEMU) $(NANOEMU_ARGS) -H $(SECS) $(NANO_ELF)

# no TUI, real time: serial output on stdout, typed lines go to the sketch; Ctrl-C stops
nanoemu_serial: nano_bin $(NANOEMU)
	./$(NANOEMU) $(NANOEMU_ARGS) --serial $(NANO_ELF)

.PHONY: nano_bin nanoemu nanoemu_headless nanoemu_serial $(NANOEMU)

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
