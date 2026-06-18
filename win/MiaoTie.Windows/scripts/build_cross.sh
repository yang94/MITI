#!/bin/bash
# ============================================================
#  macOS -> Windows 交叉编译脚本 (LLVM-MinGW)
#  Usage: bash scripts/build_cross.sh [--clean]
# ============================================================
set -e

QT_VERSION="6.8.0"
QT_ARCHIVE="mingw_64"
QT_INSTALL_DIR="${QT_WIN_ROOT:-$HOME/QtWin}"
QT_ROOT="$QT_INSTALL_DIR/$QT_VERSION/$QT_ARCHIVE"
LLVM_MINGW_DIR="$HOME/llvm-mingw"

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/build_win"
OUT_DIR="$PROJECT_DIR/out/MiaoTie_Windows"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'

echo "========================================"
echo "  MiaoTie Cross-Compile (macOS -> Win)"
echo "========================================"

# ---- Check prerequisites ----
if [ ! -f "$LLVM_MINGW_DIR/bin/x86_64-w64-mingw32-clang++" ]; then
    echo -e "${YELLOW}LLVM-MinGW not found. Run: bash scripts/setup_macos_cross.sh${NC}"
    exit 1
fi

if [ ! -f "$QT_ROOT/bin/qmake" ] && [ ! -f "$QT_ROOT/bin/qmake.exe" ]; then
    echo -e "${YELLOW}Qt $QT_VERSION Windows MinGW not found at $QT_ROOT${NC}"
    echo -e "${YELLOW}Run: bash scripts/setup_macos_cross.sh${NC}"
    exit 1
fi

# Detect Qt path (aqt may install as either 6.8.0/mingw_64 or 6.8.0/mingw_64)
if [ ! -d "$QT_ROOT" ]; then
    # Try alternate layout
    if [ -d "$QT_INSTALL_DIR/$QT_VERSION/win64_mingw" ]; then
        QT_ROOT="$QT_INSTALL_DIR/$QT_VERSION/win64_mingw"
    elif [ -d "$QT_INSTALL_DIR/win64_mingw" ]; then
        QT_ROOT="$QT_INSTALL_DIR/win64_mingw"
    fi
fi

echo "  LLVM-MinGW: $LLVM_MINGW_DIR"
echo "  Qt:         $QT_ROOT"

# ---- CMake Configure ----
echo ""
echo -e "${CYAN}[1/3] CMake Configure...${NC}"

if [ "${1}" = "--clean" ]; then
    rm -rf "$BUILD_DIR"
fi

# Add LLVM-MinGW to PATH for cmake to find tools
export PATH="$LLVM_MINGW_DIR/bin:$PATH"

cmake -S "$PROJECT_DIR" \
    -B "$BUILD_DIR" \
    -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$PROJECT_DIR/toolchain-mingw64.cmake" \
    -DCMAKE_PREFIX_PATH="$QT_ROOT" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCROSS_COMPILING=ON \
    -DCMAKE_MAKE_PROGRAM="$(which ninja 2>/dev/null || echo ninja)"

# ---- Build ----
echo ""
echo -e "${CYAN}[2/3] Building Release...${NC}"
cmake --build "$BUILD_DIR" --config Release --parallel $(sysctl -n hw.ncpu 2>/dev/null || echo 4)

# ---- Deploy & Package ----
echo ""
echo -e "${CYAN}[3/3] Collecting output...${NC}"

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

# Find the exe
EXE_PATH=$(find "$BUILD_DIR" -name "MiaoTie.exe" -not -path "*/CMakeFiles/*" | head -1)

if [ -z "$EXE_PATH" ]; then
    echo -e "${RED}[ERROR] MiaoTie.exe not found in build directory${NC}"
    find "$BUILD_DIR" -name "*.exe" -o -name "MiaoTie*" 2>/dev/null | head -10
    exit 1
fi

echo "  Found: $EXE_PATH"
cp "$EXE_PATH" "$OUT_DIR/"

# Copy resources
if [ -d "$PROJECT_DIR/resources" ]; then
    cp -r "$PROJECT_DIR/resources" "$OUT_DIR/" 2>/dev/null || true
fi

# ---- Copy Qt DLLs ----
echo "  Copying Qt DLLs..."
QT_BIN_DIR="$QT_ROOT/bin"
PLUGINS_DIR="$QT_ROOT/plugins"

if [ -d "$QT_BIN_DIR" ]; then
    # Main Qt DLLs
    for pattern in \
        "Qt6Core.dll" "Qt6Gui.dll" "Qt6Widgets.dll" "Qt6Network.dll" \
        "Qt6Svg.dll" "Qt6SvgWidgets.dll" "Qt6Qml.dll" "Qt6OpenGL.dll" \
        "Qt6Core5Compat.dll" "Qt6OpenGLWidgets.dll" \
        "libc++*.dll" "libunwind*.dll"
    do
        find "$QT_BIN_DIR" -maxdepth 1 -name "$pattern" -exec cp {} "$OUT_DIR/" \; 2>/dev/null
    done

    # platform plugin
    mkdir -p "$OUT_DIR/platforms"
    find "$PLUGINS_DIR/platforms" -name "*.dll" -exec cp {} "$OUT_DIR/platforms/" \; 2>/dev/null

    # imageformats
    mkdir -p "$OUT_DIR/imageformats"
    find "$PLUGINS_DIR/imageformats" -name "*.dll" -exec cp {} "$OUT_DIR/imageformats/" \; 2>/dev/null

    # styles
    mkdir -p "$OUT_DIR/styles"
    find "$PLUGINS_DIR/styles" -name "*.dll" -exec cp {} "$OUT_DIR/styles/" \; 2>/dev/null

    # iconengines
    mkdir -p "$OUT_DIR/iconengines"
    find "$PLUGINS_DIR/iconengines" -name "*.dll" -exec cp {} "$OUT_DIR/iconengines/" \; 2>/dev/null
fi

# Copy LLVM-MinGW runtime DLLs
LLVM_BIN="$LLVM_MINGW_DIR/bin"
if [ -d "$LLVM_BIN" ]; then
    for dll in libc++.dll libunwind.dll; do
        find "$LLVM_MINGW_DIR" -name "$dll" -path "*/x86_64-w64-mingw32/*" -exec cp {} "$OUT_DIR/" \; 2>/dev/null
    done
fi

echo ""
echo -e "${GREEN}========================================"
echo "  Build Complete!"
echo "  Output: $OUT_DIR/"
echo "  EXE:    $OUT_DIR/MiaoTie.exe"
echo "========================================${NC}"
echo ""
echo "  Copy the 'out/MiaoTie_Windows/' folder to Windows and run MiaoTie.exe"
echo ""
