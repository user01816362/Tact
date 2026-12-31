#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
ruby Scripts/check-swift-filenames.rb
find App Shared Widget Scripts/Checks Tools/Worker -name '*.swift' -print0 | xargs -0 swiftc -frontend -parse
ruby -ryaml -e 'ARGV.each { |path| YAML.load_file(path) }' project.yml .github/workflows/*.yml
for script in Scripts/*.sh Scripts/Checks/Simulator/*.sh Tools/Compiler/*.sh Tools/Worker/*.sh; do
  bash -n "$script"
done
python3 -c 'import ast, pathlib, sys
for name in sys.argv[1:]:
    ast.parse(pathlib.Path(name).read_text(), name)' Scripts/*.py Tools/Compiler/*.py
python3 Scripts/check-localizations.py
git diff --check
git diff --cached --check
