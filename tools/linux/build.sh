#!/bin/bash
# Builds libGMPasskeys.so on Ubuntu. RUN is put before each command, for a build inside a container or chroot of an older Ubuntu.
cd "$(dirname "$0")/../../source/GMPasskeys_gml/extensions/GMPasskeys/source" || exit 1
rm -rf out
${RUN:-} cmake --preset linux-clang-x64-release 2>&1 | tail -3
${RUN:-} cmake --build --preset linux-clang-x64-release 2>&1 | grep -E "warning|error|Built|Linking|FAILED" | head -30
rm -rf out
ls -l ../*.so
ldd ../libGMPasskeys.so | grep -v "libc\|libm\|ld-linux"
objdump -T ../libGMPasskeys.so | grep -oE "GLIBC_[0-9.]+" | sort -Vu | tail -1
