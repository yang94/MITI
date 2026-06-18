#!/bin/bash
# ============================================================
#  macOS -> Windows 交叉编译环境一键安装
#  Uses LLVM-MinGW (compatible with Qt 6.8 win64_mingw)
#  Usage: bash scripts/setup_macos_cross.sh
# ============================================================
set -e

QT_VERSION="6.8.0"
QT_ARCHIVE="mingw_64"
QT_INSTALL_DIR="${QT_WIN_ROOT:-$HOME/QtWin}"
LLVM_MINGW_VER="20260616"
LLVM_MINGW_DIR="$HOME/llvm-mingw"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'

echo "========================================"
echo "  MiaoTie macOS -> Windows Cross Setup"
echo "========================================"

# ---- Step 1: LLVM-MinGW cross-compiler ----
echo ""
echo -e "${CYAN}[1/3] LLVM-MinGW cross-compiler...${NC}"

CLANG="$LLVM_MINGW_DIR/bin/x86_64-w64-mingw32-clang"
if [ -f "$CLANG" ]; then
    echo "      Already installed: $LLVM_MINGW_DIR"
else
    LLVM_URL="https://github.com/mstorsjo/llvm-mingw/releases/download/${LLVM_MINGW_VER}/llvm-mingw-${LLVM_MINGW_VER}-ucrt-macos-universal.tar.xz"
    echo "      Downloading llvm-mingw ${LLVM_MINGW_VER} (~120MB)..."
    echo "      URL: $LLVM_URL"

    TARBALL="/tmp/llvm-mingw.tar.xz"
    curl -L -o "$TARBALL" "$LLVM_URL"

    echo "      Extracting to $LLVM_MINGW_DIR..."
    mkdir -p "$LLVM_MINGW_DIR"
    tar -xf "$TARBALL" -C "$LLVM_MINGW_DIR" --strip-components=1
    rm -f "$TARBALL"

    echo -e "      ${GREEN}[OK] llvm-mingw installed${NC}"
fi

# Verify
"$LLVM_MINGW_DIR/bin/x86_64-w64-mingw32-clang++" --version | head -1

# ---- Step 2: Qt 6.8.0 for Windows (MinGW/LLVM) ----
echo ""
echo -e "${CYAN}[2/3] Qt $QT_VERSION Windows MinGW...${NC}"

QT_QMAKE="$QT_INSTALL_DIR/$QT_VERSION/$QT_ARCHIVE/bin/qmake"
QT_QMAKE_EXE="$QT_INSTALL_DIR/$QT_VERSION/$QT_ARCHIVE/bin/qmake.exe"

if [ -f "$QT_QMAKE" ] || [ -f "$QT_QMAKE_EXE" ]; then
    echo "      Already installed at $QT_INSTALL_DIR/$QT_VERSION/$QT_ARCHIVE"
else
    echo "      Downloading Qt $QT_VERSION win64_mingw (~2GB)..."
    echo "      This may take 10-20 minutes..."

    # Install aqtinstall
    if ! python3 -c "import aqt" 2>/dev/null; then
        AQT_TEMP_DIR="/tmp/aqt_venv_$$"
        python3 -m venv "$AQT_TEMP_DIR"
        "$AQT_TEMP_DIR/bin/pip" install -q aqtinstall
        export PATH="$AQT_TEMP_DIR/bin:$PATH"
    fi

    # Download Qt
    python3 -m aqt install-qt windows desktop "$QT_VERSION" win64_mingw -O "$QT_INSTALL_DIR"

    echo -e "      ${GREEN}[OK] Qt installed${NC}"
fi

# ---- Step 3: Verify setup ----
echo ""
echo -e "${CYAN}[3/3] Verifying...${NC}"
echo ""
echo -e "  LLVM-MinGW: ${GREEN}$LLVM_MINGW_DIR${NC}"
echo -e "  Qt Windows: ${GREEN}$QT_INSTALL_DIR/$QT_VERSION/$QT_ARCHIVE${NC}"
echo ""
echo -e "${GREEN}========================================"
echo "  Setup complete!"
echo ""
echo "  Now run: bash scripts/build_cross.sh"
echo -e "========================================${NC}"
