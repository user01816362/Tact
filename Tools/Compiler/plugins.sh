#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
XC="$(xcode-select -p)"
PLUGINS="$XC/Platforms/iPhoneOS.platform/Developer/usr/lib/swift/host/plugins"
PLATHOST="$XC/Platforms/iPhoneOS.platform/Developer/usr/lib/swift/host"
HOST="$XC/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host"
MINOS="$IOS_MIN_VERSION"
SDKVER="$(xcrun --sdk iphoneos --show-sdk-version)"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
TRIPLE="arm64-apple-ios${MINOS}"
OUT="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.framework/Plugins"
VARIANT_SYM='_$ss042_stdlib_isOSVersionAtLeastOrVariantVersiondE0yBi1_Bw_BwBwBwBwBwtF'

rm -rf "$OUT"
mkdir -p "$OUT"

# Write Appwright's MacroOSCompat.c verbatim
cat <<'EOF' > "$TOOLCHAIN_WORK/MacroOSCompat.c"
// libMacroOSCompat.dylib: re-exports the OS libswiftCore (linked with
// -reexport_library) and adds the one libswiftCore entry point that Xcode's
// zippered macOS host swift-syntax dylibs import but iOS's libswiftCore lacks.
#include <stdbool.h>
#include <stdint.h>

#define SWIFTCALL __attribute__((swiftcall))
#define EXPORT __attribute__((visibility("default")))

extern SWIFTCALL bool stdlib_isOSVersionAtLeast(intptr_t major, intptr_t minor, intptr_t patch)
    __asm("_$ss26_stdlib_isOSVersionAtLeastyBi1_Bw_BwBwtF");

EXPORT SWIFTCALL bool stdlib_isOSVersionAtLeastOrVariantVersionAtLeast(
    intptr_t major, intptr_t minor, intptr_t patch,
    intptr_t variantMajor, intptr_t variantMinor, intptr_t variantPatch)
    __asm("_$ss042_stdlib_isOSVersionAtLeastOrVariantVersiondE0yBi1_Bw_BwBwBwBwBwtF");

bool stdlib_isOSVersionAtLeastOrVariantVersionAtLeast(
    intptr_t major, intptr_t minor, intptr_t patch,
    intptr_t variantMajor, intptr_t variantMinor, intptr_t variantPatch) {
  if (major == 9999) return true;
  if (variantMajor == 0) return stdlib_isOSVersionAtLeast(major, minor, patch);
  return stdlib_isOSVersionAtLeast(variantMajor, variantMinor, variantPatch);
}
EOF

# 1. Copy every platform plugin, testing plugins, libAppIntentSchemas,
#    libSwiftInProcPluginServer, and resolve full @rpath swift-syntax closure.
shopt -s nullglob
srcs=(
  "$PLUGINS"/*.dylib
  "$HOST/plugins/testing"/*.dylib
  "$PLATHOST/libAppIntentSchemas.dylib"
  "$HOST/libSwiftInProcPluginServer.dylib"
)
shopt -u nullglob
[ ${#srcs[@]} -gt 0 ] || { echo "No macro plugins found in Xcode toolchain" >&2; exit 1; }
for s in "${srcs[@]}"; do
  [ -f "$s" ] && cp "$s" "$OUT/"
done

while :; do
  added=0
  for f in "$OUT"/*.dylib; do
    for dep in $(otool -L "$f" | awk 'NR>1 && $1 ~ /^@rpath\//{print $1}'); do
      name=$(basename "$dep")
      [ -f "$OUT/$name" ] && continue
      src=$(ls "$HOST/$name" "$PLATHOST/$name" "$PLUGINS/$name" 2>/dev/null | head -1 || true)
      [ -n "$src" ] || { echo "unresolved $dep (from $(basename "$f"))" >&2; exit 1; }
      cp "$src" "$OUT/"
      added=1
    done
  done
  [ $added = 1 ] || break
done
chmod u+w "$OUT"/*.dylib

# 2. Build libMacroOSCompat.dylib (re-exports OS libswiftCore)
xcrun clang -target "$TRIPLE" -isysroot "$SDK" -dynamiclib -O2 \
  -install_name @rpath/libMacroOSCompat.dylib \
  -Wl,-reexport_library,"$SDK/usr/lib/swift/libswiftCore.tbd" \
  -o "$OUT/libMacroOSCompat.dylib" "$TOOLCHAIN_WORK/MacroOSCompat.c"

# 3. Thin to arm64, rewrite load paths, and retag build version to iOS
for f in "$OUT"/*.dylib; do
  name=$(basename "$f")
  [ "$name" = libMacroOSCompat.dylib ] && continue
  codesign --remove-signature "$f" 2>/dev/null || true

  # Ensure strictly thin arm64 (no universal/fat slices)
  archs=$(lipo -archs "$f")
  if [ "$archs" != "arm64" ]; then
    echo "thinning $name ($archs -> arm64)"
    lipo -thin arm64 "$f" -output "$f.thin"
    mv "$f.thin" "$f"
  fi

  args=(-id "@rpath/$name")
  while read -r dep; do
    case "$dep" in
      /System/Library/*Frameworks/*.framework/Versions/*)
        args+=(-change "$dep" "$(sed -E 's|^(.*/([^/]+)\.framework)/Versions/[^/]+/.*$|\1/\2|' <<<"$dep")") ;;
      @rpath/*/../*)
        args+=(-change "$dep" "@rpath/$(basename "$dep")") ;;
      /Applications/*) ;; # own LC_ID_DYLIB, replaced by -id
    esac
  done < <(otool -L "$f" | awk 'NR>1{print $1}')

  fixups=$(dyld_info -fixups "$f")
  if grep -qF "libswiftCore/$VARIANT_SYM" <<<"$fixups"; then
    args+=(-change /usr/lib/swift/libswiftCore.dylib @rpath/libMacroOSCompat.dylib)
    echo "compat: $name"
  fi

  loadcmds=$(otool -l "$f")
  grep -A2 LC_RPATH <<<"$loadcmds" | grep -q 'path @loader_path ' || args+=(-add_rpath @loader_path)

  install_name_tool "${args[@]}" "$f" 2>"$OUT/.int.err" || { cat "$OUT/.int.err" >&2; exit 1; }
  xcrun vtool -set-build-version ios "$MINOS" "$SDKVER" -replace -output "$f.tmp" "$f"
  mv "$f.tmp" "$f"
done

rm -f "$OUT/.int.err"
codesign -f -s - "$OUT"/*.dylib 2>&1 | grep -v 'replacing existing signature' || true
for f in "$OUT"/*.dylib; do
  printf '%-45s %10s  %s\n' "$(basename "$f")" "$(stat -f%z "$f")" \
    "$(xcrun vtool -show-build "$f" | awk '/platform|minos/{printf $2" "}')"
done
du -sh "$OUT"
