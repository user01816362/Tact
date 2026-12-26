#!/bin/bash
# Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
set -euo pipefail
SRC="$TOOLCHAIN_WORK/src"
OUT="$TOOLCHAIN_WORK/build/ios"
PKG_WORK="$TOOLCHAIN_WORK/build/pkg-ios"
FW_DIR="$TOOLCHAIN_WORK/stage/${FRAMEWORK_NAME}.framework"
IOS_SDK_PATH="$(xcrun --show-sdk-path --sdk iphoneos)"
TRIPLE="arm64-apple-ios${IOS_MIN_VERSION}"

rm -rf "$PKG_WORK" "$FW_DIR"
mkdir -p "$PKG_WORK" "$FW_DIR/Plugins" "$FW_DIR/ResourceDir"

cat <<'EOF' > "$TOOLCHAIN_WORK/otc_shims.cpp"
// In-process C ABI bridge exported by LCToolchain.framework:
//   int otc_frontend(int argc, const char * const *argv);
//   int otc_clang(int argc, const char * const *argv);
//   int otc_link(int argc, const char * const *argv);
//   int otc_link_can_run_again(void);

#include "clang/Basic/Diagnostic.h"
#include "clang/Basic/DiagnosticIDs.h"
#include "clang/Basic/DiagnosticOptions.h"
#include "clang/CodeGen/CodeGenAction.h"
#include "clang/Driver/Compilation.h"
#include "clang/Driver/Driver.h"
#include "clang/Driver/Job.h"
#include "clang/Frontend/CompilerInstance.h"
#include "clang/Frontend/CompilerInvocation.h"
#include "clang/Frontend/TextDiagnosticPrinter.h"
#include "clang/FrontendTool/Utils.h"
#include "clang/Lex/PreprocessorOptions.h"
#include "lld/Common/CommonLinkerContext.h"
#include "lld/Common/Driver.h"
#include "swift/Basic/InitializeSwiftModules.h"
#include "swift/FrontendTool/FrontendTool.h"
#include "llvm/ADT/ArrayRef.h"
#include "llvm/ADT/IntrusiveRefCntPtr.h"
#include "llvm/ADT/SmallVector.h"
#include "llvm/Support/ErrorHandling.h"
#include "llvm/Support/FileSystem.h"
#include "llvm/Support/TargetSelect.h"
#include "llvm/Support/VirtualFileSystem.h"
#include "llvm/Support/raw_ostream.h"

#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <memory>
#include <mutex>
#include <pthread.h>
#include <string>
#include <type_traits>
#include <unistd.h>
#include <vector>

#ifndef OTC_DEFAULT_TRIPLE
#define OTC_DEFAULT_TRIPLE "arm64-apple-ios17.0"
#endif

LLD_HAS_DRIVER(macho)

namespace {

constexpr size_t kToolStackBytes = 32u << 20;
constexpr int kSetupError = 127;
constexpr int kLinkerExhausted = 126;

std::atomic<bool> gLinkCanRunAgain{true};

void fatalHandler(void *, const char *reason, bool) {
  if (reason) {
    const char prefix[] = "\n[otc] LLVM fatal error: ";
    (void)!write(STDERR_FILENO, prefix, sizeof(prefix) - 1);
    (void)!write(STDERR_FILENO, reason, std::strlen(reason));
    (void)!write(STDERR_FILENO, "\n", 1);
  }
}

void installHooksOnce() {
  static std::once_flag once;
  std::call_once(once, [] {
    llvm::install_fatal_error_handler(fatalHandler, nullptr);
  });
}

std::string executablePath() {
  uint32_t size = 0;
  _NSGetExecutablePath(nullptr, &size);
  std::string path(size, '\0');
  if (_NSGetExecutablePath(path.data(), &size) != 0)
    return "swift-frontend";
  path.resize(std::strlen(path.c_str()));
  return path;
}

std::string frameworkResourceDir() {
  Dl_info info{};
  if (dladdr(reinterpret_cast<const void *>(&frameworkResourceDir), &info) == 0 ||
      !info.dli_fname) {
    return {};
  }
  std::string path(info.dli_fname);
  auto slash = path.find_last_of('/');
  if (slash == std::string::npos) {
    return {};
  }
  std::string candidate = path.substr(0, slash) + "/ResourceDir/clang";
  if (llvm::sys::fs::exists(candidate + "/include")) {
    return candidate;
  }
  return {};
}

// SFINAE adapters so DiagnosticsEngine / TextDiagnosticPrinter / CompilerInstance
// compile cleanly across both LLVM <= 20 (DiagnosticOptions *) and LLVM >= 21 (DiagnosticOptions &).
template <typename DiagOptsT = clang::DiagnosticOptions,
          std::enable_if_t<std::is_constructible_v<
              clang::TextDiagnosticPrinter, llvm::raw_ostream &, DiagOptsT &>, int> = 0>
auto makeDriverDiagnostics() {
  struct Holder {
    std::unique_ptr<DiagOptsT> opts;
    llvm::IntrusiveRefCntPtr<clang::DiagnosticsEngine> engine;
  };
  Holder h;
  h.opts = std::make_unique<DiagOptsT>();
  auto diagID = llvm::makeIntrusiveRefCnt<clang::DiagnosticIDs>();
  auto *client = new clang::TextDiagnosticPrinter(llvm::errs(), *h.opts);
  h.engine = new clang::DiagnosticsEngine(diagID, *h.opts, client, /*ShouldOwnClient=*/true);
  return h;
}

template <typename DiagOptsT = clang::DiagnosticOptions,
          std::enable_if_t<!std::is_constructible_v<
              clang::TextDiagnosticPrinter, llvm::raw_ostream &, DiagOptsT &>, int> = 0>
auto makeDriverDiagnostics() {
  struct Holder {
    llvm::IntrusiveRefCntPtr<DiagOptsT> opts;
    llvm::IntrusiveRefCntPtr<clang::DiagnosticsEngine> engine;
  };
  Holder h;
  h.opts = new DiagOptsT();
  auto diagID = llvm::makeIntrusiveRefCnt<clang::DiagnosticIDs>();
  auto *client = new clang::TextDiagnosticPrinter(llvm::errs(), h.opts.get());
  h.engine = new clang::DiagnosticsEngine(diagID, h.opts.get(), client, /*ShouldOwnClient=*/true);
  return h;
}

int runCC1Job(llvm::ArrayRef<const char *> cc1Args) {
  auto diags = makeDriverDiagnostics();
  auto ci = std::make_shared<clang::CompilerInvocation>();
  bool parsed = clang::CompilerInvocation::CreateFromArgs(*ci, cc1Args, *diags.engine);
  if (!parsed || diags.engine->hasErrorOccurred()) {
    return 1;
  }

  // Enable freeing AST/CodeGen state between in-process iOS invocations (Nyxian pattern).
  ci->getPreprocessorOpts().RetainRemappedFileBuffers = true;
  ci->getFrontendOpts().DisableFree = false;

  if (ci->getHeaderSearchOpts().ModuleCachePath.empty()) {
    if (const char *tmpDir = std::getenv("TMPDIR")) {
      std::string cachePath = std::string(tmpDir) + "/lc-clang-module-cache";
      (void)llvm::sys::fs::create_directories(cachePath);
      ci->getHeaderSearchOpts().ModuleCachePath = cachePath;
    }
  }

  clang::CompilerInstance clangInst(std::move(ci));
  clangInst.createVirtualFileSystem(llvm::vfs::getRealFileSystem());
  clangInst.createDiagnostics();
  if (!clangInst.hasDiagnostics()) {
    return 1;
  }

  bool ok = clang::ExecuteCompilerInvocation(&clangInst);
  return (ok && !clangInst.getDiagnostics().hasErrorOccurred()) ? 0 : 1;
}

using ToolFn = int (*)(llvm::ArrayRef<const char *>);

struct ToolCall {
  ToolFn fn;
  std::vector<const char *> args;
  int rc;
};

void *trampoline(void *p) {
  auto *call = static_cast<ToolCall *>(p);
  call->rc = call->fn(call->args);
  return nullptr;
}

int runOnToolThread(ToolFn fn, int argc, const char *const *argv) {
  if (argc < 0 || (argc > 0 && argv == nullptr)) {
    return kSetupError;
  }
  installHooksOnce();

  ToolCall call{fn, std::vector<const char *>(argv, argv + argc), kSetupError};
  pthread_attr_t attr;
  pthread_attr_init(&attr);
  pthread_attr_setstacksize(&attr, kToolStackBytes);
  pthread_t thread;
  int err = pthread_create(&thread, &attr, trampoline, &call);
  pthread_attr_destroy(&attr);
  if (err == 0) {
    pthread_join(thread, nullptr);
  } else {
    const char msg[] = "[otc] pthread_create failed\n";
    (void)!write(STDERR_FILENO, msg, sizeof(msg) - 1);
  }

  llvm::outs().flush();
  llvm::errs().flush();
  std::fflush(stdout);
  std::fflush(stderr);
  return call.rc;
}

int frontendMain(llvm::ArrayRef<const char *> rawArgs) {
  static std::once_flag swiftModulesOnce;
  std::call_once(swiftModulesOnce, [] { initializeSwiftModules(); });

  std::vector<const char *> args;
  args.reserve(rawArgs.size());
  size_t startIdx = 0;
  if (!rawArgs.empty() && rawArgs[0] != nullptr) {
    const char *first = rawArgs[0];
    const char *slash = std::strrchr(first, '/');
    const char *base = slash ? slash + 1 : first;
    if (std::strcmp(base, "swift-frontend") == 0 ||
        std::strcmp(base, "swiftc") == 0 ||
        std::strcmp(base, "swift") == 0) {
      startIdx = 1;
    }
  }
  if (startIdx < rawArgs.size() && rawArgs[startIdx] != nullptr &&
      std::strcmp(rawArgs[startIdx], "-frontend") == 0) {
    ++startIdx;
  }
  for (size_t i = startIdx; i < rawArgs.size(); ++i) {
    if (rawArgs[i] != nullptr) {
      args.push_back(rawArgs[i]);
    }
  }

  static const std::string argv0 = executablePath();
  return swift::performFrontend(args, argv0.c_str(),
                                reinterpret_cast<void *>(&frontendMain));
}

int clangMain(llvm::ArrayRef<const char *> rawArgs) {
  static std::once_flag llvmTargetsOnce;
  std::call_once(llvmTargetsOnce, [] {
    LLVMInitializeAArch64TargetInfo();
    LLVMInitializeAArch64Target();
    LLVMInitializeAArch64TargetMC();
    LLVMInitializeAArch64AsmPrinter();
    LLVMInitializeAArch64AsmParser();
  });

  if (rawArgs.empty()) {
    return 1;
  }

  if (rawArgs[0] && std::strcmp(rawArgs[0], "-cc1") == 0) {
    return runCC1Job(rawArgs.drop_front(1));
  }
  if (rawArgs.size() >= 2 && rawArgs[1] && std::strcmp(rawArgs[1], "-cc1") == 0) {
    return runCC1Job(rawArgs.drop_front(2));
  }

  std::vector<const char *> driverArgs;
  driverArgs.reserve(rawArgs.size() + 4);
  const char *clangExe = "clang";
  if (rawArgs[0] && rawArgs[0][0] != '-') {
    clangExe = rawArgs[0];
  } else {
    driverArgs.push_back(clangExe);
  }

  bool hasResourceDir = false;
  for (const char *a : rawArgs) {
    if (!a) continue;
    if (std::strcmp(a, "-resource-dir") == 0 ||
        std::strncmp(a, "-resource-dir=", 14) == 0) {
      hasResourceDir = true;
    }
    driverArgs.push_back(a);
  }

  std::string detectedResourceDir;
  if (!hasResourceDir) {
    detectedResourceDir = frameworkResourceDir();
    if (!detectedResourceDir.empty()) {
      driverArgs.push_back("-resource-dir");
      driverArgs.push_back(detectedResourceDir.c_str());
    }
  }

  auto diags = makeDriverDiagnostics();
  clang::driver::Driver theDriver(clangExe, OTC_DEFAULT_TRIPLE, *diags.engine);
  theDriver.setTitle("LCToolchain clang");

  std::unique_ptr<clang::driver::Compilation> comp(
      theDriver.BuildCompilation(driverArgs));
  if (!comp || diags.engine->hasErrorOccurred()) {
    return 1;
  }

  int rc = 0;
  bool ranAny = false;
  for (const auto &job : comp->getJobs()) {
    const auto &cmdArgs = job.getArguments();
    if (cmdArgs.empty()) continue;
    if (std::strcmp(cmdArgs[0], "-cc1") != 0) {
      llvm::errs() << "[otc_clang] skipping non-cc1 driver job: "
                   << job.getExecutable() << "\n";
      continue;
    }
    ranAny = true;
    llvm::SmallVector<const char *, 64> cc1Args(cmdArgs.begin() + 1, cmdArgs.end());
    rc = runCC1Job(cc1Args);
    if (rc != 0) {
      return rc;
    }
  }
  return ranAny ? rc : 1;
}

int linkMain(llvm::ArrayRef<const char *> rawArgs) {
  std::vector<const char *> full;
  full.reserve(rawArgs.size() + 1);
  if (rawArgs.empty() || !rawArgs[0] ||
      (std::strcmp(rawArgs[0], "ld64.lld") != 0 &&
       std::strstr(rawArgs[0], "ld64.lld") == nullptr)) {
    full.push_back("ld64.lld");
  }
  for (const char *a : rawArgs) {
    if (a) {
      full.push_back(a);
    }
  }
  lld::Result r = lld::lldMain(full, llvm::outs(), llvm::errs(),
                               {{lld::Darwin, &lld::macho::link}});
  lld::CommonLinkerContext::destroy();
  gLinkCanRunAgain.store(r.canRunAgain);
  return r.retCode;
}

} // namespace

extern "C" {

__attribute__((visibility("default")))
int otc_frontend(int argc, const char *const *argv) {
  return runOnToolThread(frontendMain, argc, argv);
}

__attribute__((visibility("default")))
int otc_clang(int argc, const char *const *argv) {
  return runOnToolThread(clangMain, argc, argv);
}

__attribute__((visibility("default")))
int otc_link(int argc, const char *const *argv) {
  if (!gLinkCanRunAgain.load()) {
    return kLinkerExhausted;
  }
  return runOnToolThread(linkMain, argc, argv);
}

__attribute__((visibility("default")))
int otc_link_can_run_again(void) {
  return gLinkCanRunAgain.load() ? 1 : 0;
}

__attribute__((visibility("default")))
int otc_abi_version(void) {
  return 2;
}

} // extern "C"
EOF

xcrun clang++ -c -std=c++17 -O2 -fno-rtti -fno-exceptions -DNDEBUG \
  -DOTC_DEFAULT_TRIPLE="\"${TRIPLE}\"" \
  -target "$TRIPLE" -isysroot "$IOS_SDK_PATH" \
  -I "$SRC/swift/include" -I "$OUT/swift/include" \
  -I "$SRC/llvm-project/llvm/include" -I "$OUT/llvm/include" \
  -I "$SRC/llvm-project/clang/include" -I "$OUT/llvm/tools/clang/include" \
  -I "$SRC/llvm-project/lld/include" \
  "$TOOLCHAIN_WORK/otc_shims.cpp" -o "$PKG_WORK/otc_shims.o"

# Extract exact static .a/.o inputs and system/Swift link flags from
# swift-frontend and lld ninja link commands (excluding executable main() objects).
python3 - "$OUT/swift" "$OUT/llvm" "$PKG_WORK" <<'PY'
import os
import re
import shlex
import subprocess
import sys
from pathlib import Path

swift_dir, llvm_dir, pkg_work = map(Path, sys.argv[1:4])

exclude_obj = re.compile(r"/driver(\.cpp)?\.o$|/lld\.cpp\.o$|/lld-driver\.cpp\.o$")

def expand_tokens(raw_tokens, build_dir: Path):
    expanded = []
    for tok in raw_tokens:
        if tok.startswith("@") and len(tok) > 1:
            rsp = Path(tok[1:])
            if not rsp.is_absolute():
                rsp = build_dir / rsp
            if rsp.is_file():
                expanded.extend(expand_tokens(shlex.split(rsp.read_text()), build_dir))
                continue
        expanded.append(tok)
    return expanded

def parse_link_cmd(build_dir: Path, target: str):
    out = subprocess.check_output(
        ["ninja", "-C", str(build_dir), "-t", "commands", target],
        text=True,
    )
    lines = [ln.strip() for ln in out.splitlines() if ln.strip()]
    assert lines, f"No ninja commands for {target}"
    # Split compound ninja commands (e.g. `: && clang++ ... && :`) into segments
    # and select the link segment with the most .a/.o inputs.
    tokens = shlex.split(lines[-1])
    segments = [[]]
    for tok in tokens:
        if tok in ("&&", ";", "||"):
            segments.append([])
        else:
            segments[-1].append(tok)

    best_inputs, best_flags = [], []
    for seg in segments:
        seg_tokens = expand_tokens(seg, build_dir)
        inputs = []
        sys_flags = []
        i = 0
        while i < len(seg_tokens):
            tok = seg_tokens[i]
            if tok == "-o":
                i += 2
                continue
            if tok == "-framework" and i + 1 < len(seg_tokens):
                sys_flags.append(("-framework", seg_tokens[i + 1]))
                i += 2
                continue
            if tok == "-L" and i + 1 < len(seg_tokens):
                sys_flags.append(("-L", seg_tokens[i + 1]))
                i += 2
                continue
            if tok.startswith("-L"):
                sys_flags.append((tok,))
                i += 1
                continue
            if tok.startswith("-l"):
                sys_flags.append((tok,))
                i += 1
                continue
            if tok.endswith(".tbd"):
                p = tok if os.path.isabs(tok) else str((build_dir / tok).resolve())
                sys_flags.append((p,))
                i += 1
                continue
            if tok.endswith(".a") or tok.endswith(".o"):
                p = tok if os.path.isabs(tok) else str((build_dir / tok).resolve())
                if not exclude_obj.search(p):
                    inputs.append(p)
                i += 1
                continue
            i += 1
        if len(inputs) > len(best_inputs):
            best_inputs, best_flags = inputs, sys_flags
    assert best_inputs, f"No static inputs found in ninja link command for {target}"
    return best_inputs, best_flags

swift_inputs, swift_flags = parse_link_cmd(swift_dir, "swift-frontend")
lld_inputs, lld_flags = parse_link_cmd(llvm_dir, "lld")

# Add all non-test Clang & LLVM static libs built for iOS arm64 so
# otc_clang (Driver + FrontendTool + CodeGen + Rewrite + ExtractAPI)
# resolves every transitive symbol; -Wl,-dead_strip discards unused code.
clang_inputs = []
llvm_lib_dir = llvm_dir / "lib"
for pattern in ("libclang*.a", "libLLVM*.a"):
    for p in sorted(llvm_lib_dir.glob(pattern)):
        if p.is_file() and "Test" not in p.name and "gtest" not in p.name and "gmock" not in p.name:
            clang_inputs.append(str(p.resolve()))

seen_inputs = set()
ordered_inputs = []
for p in swift_inputs + lld_inputs + clang_inputs:
    if p not in seen_inputs:
        seen_inputs.add(p)
        ordered_inputs.append(p)

seen_flags = set()
ordered_flags = []
for item in swift_flags + lld_flags:
    if item not in seen_flags:
        seen_flags.add(item)
        ordered_flags.extend(item)

assert ordered_inputs, "Failed to extract static inputs from ninja commands"
(pkg_work / "inputs.rsp").write_text("\n".join(shlex.quote(p) for p in ordered_inputs) + "\n")
(pkg_work / "sysflags.rsp").write_text("\n".join(shlex.quote(f) for f in ordered_flags) + "\n")
print(f"Extracted {len(ordered_inputs)} static inputs and {len(ordered_flags)} link flag tokens")
PY

xcrun --sdk iphoneos clang++ -dynamiclib \
  -target "$TRIPLE" -isysroot "$IOS_SDK_PATH" -arch arm64 \
  -install_name "@rpath/${FRAMEWORK_NAME}.framework/${FRAMEWORK_NAME}" \
  -L "$IOS_SDK_PATH/usr/lib/swift" \
  -Wl,-rpath,@loader_path/Plugins \
  -Wl,-rpath,/usr/lib/swift \
  -Wl,-dead_strip \
  -Wl,-exported_symbol,_otc_frontend \
  -Wl,-exported_symbol,_otc_clang \
  -Wl,-exported_symbol,_otc_link \
  -Wl,-exported_symbol,_otc_link_can_run_again \
  -Wl,-exported_symbol,_otc_abi_version \
  "$PKG_WORK/otc_shims.o" \
  @"$PKG_WORK/inputs.rsp" \
  @"$PKG_WORK/sysflags.rsp" \
  -lz -lcompression -lc++ \
  -o "$FW_DIR/${FRAMEWORK_NAME}"

strip -x "$FW_DIR/${FRAMEWORK_NAME}"
ls -lh "$FW_DIR/${FRAMEWORK_NAME}"
