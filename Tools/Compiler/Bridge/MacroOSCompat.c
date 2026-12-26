// Appwright MacroOSCompat.c, via LiveContainer cf50daa.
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
