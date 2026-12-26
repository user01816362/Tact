// Adapted for Tact from user01816362/LiveContainer cf50daa, build-toolchain.yml (AGPL-3.0).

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
