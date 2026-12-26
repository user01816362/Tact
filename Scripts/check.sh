#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
find App Shared Widget Scripts/Interface -name '*.swift' -print0 | xargs -0 swiftc -frontend -parse
ruby -ryaml -e 'ARGV.each { |path| YAML.load_file(path) }' project.yml .github/workflows/*.yml
git diff --check
git diff --cached --check
