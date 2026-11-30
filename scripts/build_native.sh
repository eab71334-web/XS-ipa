#!/usr/bin/env bash
# Builds OpenSSL + zsign as static libraries for iOS arm64 into native/lib.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/.native-build"
OUT="$ROOT/native"
MIN_IOS=14.0
OPENSSL_VER=3.3.2

mkdir -p "$WORK" "$OUT/lib"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"

# ---------- OpenSSL ----------
if [ ! -f "$OUT/lib/libcrypto.a" ]; then
  cd "$WORK"
  curl -fsSL "https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL_VER/openssl-$OPENSSL_VER.tar.gz" | tar xz
  cd "openssl-$OPENSSL_VER"
  ./Configure ios64-xcrun no-shared no-tests no-apps no-dso no-async \
    --prefix="$WORK/openssl-install" "-miphoneos-version-min=$MIN_IOS"
  make -j"$(sysctl -n hw.ncpu)" build_libs
  make install_dev
  cp "$WORK/openssl-install/lib/libssl.a" "$WORK/openssl-install/lib/libcrypto.a" "$OUT/lib/"
fi
OPENSSL_INC="$WORK/openssl-install/include"
[ -d "$OPENSSL_INC" ] || { echo "OpenSSL headers missing (delete native/lib and rebuild)"; exit 1; }

# ---------- zsign ----------
cd "$WORK"
rm -rf zsign obj
git clone --depth 1 https://github.com/zhlynn/zsign.git
mkdir obj
cd zsign

# Find the file that defines main() so we can rename it.
MAIN_FILE="$(grep -rlE '^int main\s*\(' src | head -n1)"
echo "zsign main() lives in: $MAIN_FILE"

i=0
for f in $(find src -name '*.cpp') "$OUT/bridge.cpp"; do
  i=$((i+1))
  EXTRA=""
  [ "$f" = "$MAIN_FILE" ] && EXTRA="-Dmain=zsign_main"
  xcrun --sdk iphoneos clang++ -std=gnu++17 -arch arm64 -isysroot "$SDK" \
    -miphoneos-version-min=$MIN_IOS -O2 -w \
    -include "$OUT/shim.h" \
    -I"$OPENSSL_INC" -Isrc -Isrc/common $EXTRA \
    -c "$f" -o "$WORK/obj/$i.o"
done

rm -f "$OUT/lib/libzsign.a"
xcrun --sdk iphoneos libtool -static -o "$OUT/lib/libzsign.a" "$WORK"/obj/*.o
echo "Built: $(ls -1 "$OUT/lib")"
