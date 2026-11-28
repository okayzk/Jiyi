#!/bin/bash
# Modified by Targo contributors.
# Holds the source tree to its one rule: a feature folder under Sources/Jiyi/ uses only
# its own code and Sources/Jiyi/Support/; features are joined by App/ through callbacks.
# The compiler is the judge: Support/ must build on its own, and each feature folder
# with Support/ and nothing else. A type taken from another feature fails to compile.
# Ported from Kamira's scripts/check_structure.sh.
#
# Usage: check_structure.sh [--jobs N] [--all]
#   Checks the feature folders the uncommitted changes touch (with a clean tree, the
#   last commit's), all of them when Support/ changed, none when only App/ did.
#   --jobs N  how many folders are checked at once (default: half the processors)
#   --all     every folder, whatever changed
set -euo pipefail
cd "$(dirname "$0")/.."
SPARKLE="$(./Scripts/sparkle.sh)"
ROOT=Sources/Jiyi

support_files() { find "$ROOT/Support" -name '*.swift' | sort; }

# 编译器的退出状态决定检查结果；诊断只用来说明原因。
typecheck() {
  local diagnostics
  if ! diagnostics="$(/usr/bin/xcrun swiftc -typecheck -swift-version 5 -target "$(uname -m)-apple-macos15.0" -F "$SPARKLE" "$@" 2>&1)"; then
    printf '%s\n' "$diagnostics" | head -20 || true
    return 1
  fi
}

# One feature folder with Support/; run by xargs below, one process per folder.
if [ "${1:-}" = --one ]; then
  files=()
  while IFS= read -r file; do files+=("$file"); done < <(support_files; find "$ROOT/$2" -name '*.swift' | sort)
  if out="$(typecheck "${files[@]}")"; then exit 0; fi
  printf '%s/ uses more than itself and Support/:\n%s\n' "$2" "$out"
  exit 1
fi

jobs=$(( $(sysctl -n hw.ncpu) / 2 ))
all=0
while [ $# -gt 0 ]; do
  case "$1" in
    --jobs) jobs="$2"; shift 2 ;;
    --all) all=1; shift ;;
    *) echo "usage: $0 [--jobs N] [--all]" >&2; exit 2 ;;
  esac
done
[ "$jobs" -ge 1 ] || jobs=1

features=()
for dir in "$ROOT"/*/; do
  name="$(basename "$dir")"
  if [ "$name" != App ] && [ "$name" != Support ]; then features+=("$name"); fi
done

# The folders that changed: uncommitted (both sides of a rename), or with a clean tree
# the last commit.
changed="$(git status --porcelain -- "$ROOT" | sed -E 's/^.. //; s/ -> /\n/')"
[ -n "$changed" ] || changed="$(git diff --name-only HEAD~1 HEAD -- "$ROOT")"
folders="$(printf '%s\n' "$changed" | sed -nE 's|^"?Sources/Jiyi/([^/]+)/.*|\1|p' | sort -u)"

if [ "$all" = 1 ] || printf '%s\n' "$folders" | grep -qx Support; then
  check=("${features[@]}")
else
  check=()
  for name in "${features[@]}"; do
    if printf '%s\n' "$folders" | grep -qx "$name"; then check+=("$name"); fi
  done
fi

support=()
while IFS= read -r file; do support+=("$file"); done < <(support_files)
if ! out="$(typecheck "${support[@]}")"; then
  printf 'Support/ does not build on its own:\n%s\n' "$out"
  exit 1
fi
if [ ${#check[@]} -eq 0 ]; then
  echo "Structure holds: Support/ builds on its own; no feature folder changed."
  exit 0
fi
printf '%s\n' "${check[@]}" | xargs -P "$jobs" -I{} "$0" --one {} \
  || exit 1
echo "Structure holds: Support/ builds on its own, and so do ${check[*]} with it ($jobs at a time)."
