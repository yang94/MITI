# ============================================================
#  macOS -> Windows (x86_64) cross-compilation toolchain
#  Uses LLVM-MinGW (compatible with Qt 6.8 win64_mingw)
#
#  The Qt 6.8 win64_mingw package is compiled with LLVM-MinGW
#  (libc++ ABI), so we must use the same toolchain.
# ============================================================

set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_VERSION 10)
set(CMAKE_SYSTEM_PROCESSOR x86_64)

# --- LLVM-MinGW toolchain ---
set(LLVM_MINGW_DIR "$ENV{HOME}/llvm-mingw")
if(NOT EXISTS "${LLVM_MINGW_DIR}/bin/x86_64-w64-mingw32-clang++")
    message(FATAL_ERROR
        "LLVM-MinGW not found at ${LLVM_MINGW_DIR}\n"
        "Run: bash scripts/setup_macos_cross.sh")
endif()

set(CMAKE_C_COMPILER    "${LLVM_MINGW_DIR}/bin/x86_64-w64-mingw32-clang"   CACHE FILEPATH "C compiler")
set(CMAKE_CXX_COMPILER  "${LLVM_MINGW_DIR}/bin/x86_64-w64-mingw32-clang++" CACHE FILEPATH "CXX compiler")
set(CMAKE_RC_COMPILER   "${LLVM_MINGW_DIR}/bin/x86_64-w64-mingw32-windres" CACHE FILEPATH "Resource compiler")
set(CMAKE_AR            "${LLVM_MINGW_DIR}/bin/llvm-ar"                     CACHE FILEPATH "Archiver")
set(CMAKE_RANLIB        "${LLVM_MINGW_DIR}/bin/llvm-ranlib"                 CACHE FILEPATH "Ranlib")
set(CMAKE_LINKER        "${LLVM_MINGW_DIR}/bin/ld.lld"                      CACHE FILEPATH "Linker")

# --- Don't try to run target binaries on host ---
set(CMAKE_CROSSCOMPILING TRUE)
set(CROSS_COMPILING TRUE)

# --- Root paths ---
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

# --- Windows definitions ---
add_compile_definitions(
    WIN32
    _WIN32
    _WINDOWS
    UNICODE
    _UNICODE
    NOMINMAX
)

# --- Use libc++ (matches Qt 6 win64_mingw ABI) ---
set(CMAKE_CXX_FLAGS_INIT "-stdlib=libc++ -fuse-ld=lld")
set(CMAKE_EXE_LINKER_FLAGS_INIT "-fuse-ld=lld -stdlib=libc++")

# --- Threading ---
set(CMAKE_THREAD_LIBS_INIT "-lpthread")
set(THREADS_PREFER_PTHREAD_FLAG ON)

# --- Pkg-config ---
set(PKG_CONFIG_EXECUTABLE "$ENV{HOME}/llvm-mingw/bin/x86_64-w64-mingw32-pkg-config" CACHE FILEPATH "pkg-config")
