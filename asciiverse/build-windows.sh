#!/bin/sh
# Windows build, x64 and ARM64, in MSYS2 (UCRT64 and CLANGARM64, with
# clang): against PDCurses 3.9 (asciiverse/win-pdcurses.sh), linked
# statically, with asciiverse/win-compat.h for the POSIX calls MinGW lacks,
# asciiverse/win/ for Unix-only headers and asciiverse/win-curses/ for
# ncurses' names. Leaves stage-win/, laid out as the other archives with
# asciiportal.exe at the top; the release workflow zips it.
set -eu
cd "$(dirname "$0")/.."
export CC="${CC:-clang}"
sh asciiverse/win-pdcurses.sh
pdc=$(cygpath -m "$PWD/build/pdcurses"); hw=$(cygpath -m "$PWD/asciiverse")
WFLAGS="-std=gnu11 -O2 -DPDC_WIDE -DPDC_FORCE_UTF8 -DNOMACROS -DNCURSES_MOUSE_VERSION=2 -I$hw/win-curses -I$pdc -I$hw/win -include $hw/win-compat.h"
WLIBS="-static $pdc/pdcurses.a -lpthread"
rm -rf stage-win && mkdir -p stage-win
# yaml-cpp as in asciiverse/build.sh, from source and static (with
# <cstdint> included first: 0.8.0 uses uint16_t without it, which GCC 15's
# libstdc++, UCRT64's, no longer brings in by the way); the game in
# C++ with the same flags, maps/ beside asciiportal.exe, where main.cpp's
# chdir to the program's folder finds them
YAML_CPP=0.8.0
AP_VERSION=1.3-beta8
CXX="${CXX:-clang++}"
[ -d build/yaml-cpp ] || git clone -q --depth 1 -b "$YAML_CPP" https://github.com/jbeder/yaml-cpp build/yaml-cpp
cmake -S build/yaml-cpp -B build/yaml-cpp-build -G "${CMAKE_GENERATOR:-Ninja}" \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER="$CXX" \
  -DCMAKE_CXX_FLAGS="-include cstdint" \
  -DYAML_CPP_BUILD_TESTS=OFF -DYAML_CPP_BUILD_TOOLS=OFF \
  -DYAML_CPP_BUILD_CONTRIB=OFF -DYAML_BUILD_SHARED_LIBS=OFF \
  -DCMAKE_POLICY_VERSION_MINIMUM=3.5 ${CMAKE_ARGS:-} >/dev/null
cmake --build build/yaml-cpp-build -j 4 > build/yaml-cpp.log 2>&1 \
  || { cat build/yaml-cpp.log; exit 1; }
CXXFLAGS=$(echo "$WFLAGS" | sed 's/-std=gnu11/-std=gnu++17/')
$CXX $CXXFLAGS -w -DAP_VERSION="\"$AP_VERSION\"" -D__NOSDL__ -D__NOSOUND__ \
  -DYAML_CPP_STATIC_DEFINE -Ibuild/yaml-cpp/include \
  src/ap_pager.cpp src/ap_object.cpp src/ap_maps.cpp src/ap_filemgr.cpp \
  src/ap_input.cpp src/ap_draw.cpp src/ap_play.cpp src/main.cpp src/menu.cpp \
  build/yaml-cpp-build/libyaml-cpp.a $WLIBS -o stage-win/asciiportal.exe
strip stage-win/asciiportal.exe
cp -R maps stage-win/maps
find stage-win/maps -name '*.ogg' -delete
cp LICENSE README.md PATCHES.md stage-win/
