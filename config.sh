#!/usr/bin/env bash
# atomicx2: install everything the build, the boards and the emulator need, on macOS or Debian/Ubuntu.
# Safe to run again: what is already there at the pinned version is skipped.
#
#   ./config.sh                 host tools, arduino-cli, the board cores, submodules + build, VS Code extension
#   ./config.sh --esp8266       also the ESP8266 core (make nodemcu)
#   ./config.sh --no-vscode     skip the edb VS Code extension (make vscode)
#   ./config.sh --no-build      skip make (submodules, demo, arduinoemu, edb)
#   ./config.sh --help
#
# The cores are pinned to the versions this repository is tested with; override one with an environment
# variable, e.g. CORE_STM32=STMicroelectronics:stm32@3.1.0 ./config.sh
# Board Manager URLs are passed per command (--additional-urls): the arduino-cli configuration is not changed.
set -euo pipefail

CORE_AVR=${CORE_AVR:-arduino:avr@1.8.7}
CORE_SAMD=${CORE_SAMD:-arduino:samd@1.8.14}
CORE_SAM=${CORE_SAM:-arduino:sam@1.6.12}
CORE_STM32=${CORE_STM32:-STMicroelectronics:stm32@3.1.0}
CORE_ESP8266=${CORE_ESP8266:-esp8266:esp8266}
URL_STM32=https://github.com/stm32duino/BoardManagerFiles/raw/main/package_stmicroelectronics_index.json
URL_ESP8266=https://arduino.esp8266.com/stable/package_esp8266com_index.json
ARDUINO_CLI_INSTALLER=https://raw.githubusercontent.com/arduino/arduino-cli/master/install.sh
LOCAL_BIN=$HOME/.local/bin

want_esp8266=0
want_vscode=1
want_build=1
for arg in "$@"; do
    case "$arg" in
        --esp8266) want_esp8266=1 ;;
        --no-vscode) want_vscode=0 ;;
        --no-build) want_build=0 ;;
        -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $arg (see --help)" >&2; exit 2 ;;
    esac
done

cd "$(dirname "$0")"
os=$(uname -s)
step() { printf '\n==> %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

step "Host tools: git, make, a C++11 compiler"
case "$os" in
    Darwin)
        if ! xcode-select -p >/dev/null 2>&1; then
            echo "The Xcode command line tools are missing: run 'xcode-select --install', then this script again." >&2
            exit 1
        fi
        ;;
    Linux)
        missing=""
        have git || missing="$missing git"
        have make || missing="$missing make"
        have g++ || missing="$missing g++"
        have curl || missing="$missing curl"
        if [ -n "$missing" ]; then
            if have apt-get; then
                sudo apt-get update
                sudo apt-get install -y build-essential git curl
            else
                echo "Install:$missing (no apt-get here), then run this script again." >&2
                exit 1
            fi
        fi
        ;;
    *) echo "unsupported system: $os (macOS and Linux only)" >&2; exit 1 ;;
esac
echo "ok: $(git --version), $(make --version | head -1), $(c++ --version | head -1)"

step "arduino-cli"
if ! have arduino-cli; then
    if [ "$os" = Darwin ] && have brew; then
        brew install arduino-cli
    else
        mkdir -p "$LOCAL_BIN"
        curl -fsSL "$ARDUINO_CLI_INSTALLER" | BINDIR="$LOCAL_BIN" sh
        export PATH="$LOCAL_BIN:$PATH"
        echo "note: arduino-cli is in $LOCAL_BIN: add it to PATH in your shell profile"
    fi
fi
arduino-cli version

# core_install <platform@version> [board manager url]: skipped when that version is already installed
core_install() {
    local spec=$1 url=${2:-} id=${1%@*} ver=""
    [ "$id" != "$spec" ] && ver=${spec#*@}
    local urlopt=()
    [ -n "$url" ] && urlopt=(--additional-urls "$url")
    local now
    now=$(arduino-cli core list ${urlopt[@]+"${urlopt[@]}"} 2>/dev/null | awk -v id="$id" '$1 == id { print $2 }')
    if [ -n "$now" ] && { [ -z "$ver" ] || [ "$now" = "$ver" ]; }; then
        echo "ok: $id $now"
        return
    fi
    arduino-cli core update-index ${urlopt[@]+"${urlopt[@]}"}
    arduino-cli core install "$spec" ${urlopt[@]+"${urlopt[@]}"}
}

step "Board cores (Nano/Mega, Zero, Due, Blue Pill)"
core_install "$CORE_AVR"
core_install "$CORE_SAMD"
core_install "$CORE_SAM"
core_install "$CORE_STM32" "$URL_STM32"
if [ "$want_esp8266" = 1 ]; then
    step "ESP8266 core (make nodemcu)"
    core_install "$CORE_ESP8266" "$URL_ESP8266"
fi

if [ "$os" = Darwin ] && [ "$(uname -m)" = arm64 ] && ! arch -x86_64 /usr/bin/true 2>/dev/null; then
    echo "note: Apple Silicon without Rosetta: the AVR core's compiler is x86-64 only;"
    echo "      install Rosetta (softwareupdate --install-rosetta) or https://github.com/solariun/arduino-avr-arm64"
fi

if [ "$want_build" = 1 ]; then
    step "Submodules (sync, init, update) and build: demo, arduinoemu, edb"
    make
fi

if [ "$want_vscode" = 1 ]; then
    step "VS Code extension for edb"
    make vscode
fi

step "Done"
echo "make help lists every target; VS Code: restart it, then Run and Debug."
