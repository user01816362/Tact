// Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).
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
#error "Set OTC_DEFAULT_TRIPLE to the deployment target"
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

#include "ClangDriver.inc"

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
