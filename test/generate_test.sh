#!/usr/bin/env bash
# Smoke test for bin/generate. Copies the generator to a temporary
# directory, records fake releases from a fixture dist/, rebuilds from
# a fixture catalog, and checks the formulae.

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

platforms="darwin-arm64 linux-arm64 linux-x86_64"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_eq() {
  [ "$1" = "$2" ] || fail "$3: expected '$2', got '$1'"
}

assert_contains() {
  grep -Fq -- "$2" "$1" || fail "$3: '$2' is not in $1"
}

# Writes a fake tarball and its sidecar for each platform.
make_dist() {
  local version="$1" platform tarball

  for platform in $platforms; do
    tarball="koja-v$version-$platform.tar.gz"
    printf 'fake %s %s\n' "$version" "$platform" >"$work/dist/$tarball"
    (cd "$work/dist" && shasum -a 256 "$tarball" >"$tarball.sha256")
  done
}

sidecar_sha() {
  awk '{ print $1 }' "$work/dist/koja-v$1-$2.tar.gz.sha256"
}

formula_version() {
  sed -n 's|^  url ".*/download/v\([^/]*\)/.*"$|\1|p' "$work/Formula/$1.rb"
}

cp -R "$root/bin" "$work/bin"
mkdir -p "$work/dist"

# The first release writes both formulae.
make_dist 0.21.3
"$work/bin/generate" 0.21.3 "$work/dist" >/dev/null

assert_eq "$(formula_version koja)" "0.21.3" "koja after the first release"
assert_eq "$(formula_version koja@0.21)" "0.21.3" "koja@0.21 after the first release"

formula="$work/Formula/koja@0.21.rb"
assert_contains "$formula" "class KojaAT021 < Formula" "line class name"
assert_contains "$formula" "keg_only :versioned_formula" "line formula is keg-only"
for platform in $platforms; do
  assert_contains "$formula" \
    "url \"https://github.com/koja-lang/koja/releases/download/v0.21.3/koja-v0.21.3-$platform.tar.gz\"" \
    "$platform url"
  assert_contains "$formula" "sha256 \"$(sidecar_sha 0.21.3 "$platform")\"" "$platform sha256"
done

formula="$work/Formula/koja.rb"
assert_contains "$formula" "class Koja < Formula" "koja class name"
if grep -q "keg_only" "$formula"; then
  fail "koja must not be keg-only"
fi

# A new minor line gets its own formula and moves koja forward.
make_dist 0.22.0
"$work/bin/generate" 0.22.0 "$work/dist" >/dev/null

assert_eq "$(formula_version koja)" "0.22.0" "koja after a new line"
assert_eq "$(formula_version koja@0.22)" "0.22.0" "koja@0.22 after a new line"
assert_eq "$(formula_version koja@0.21)" "0.21.3" "koja@0.21 after a new line"
assert_contains "$work/Formula/koja@0.22.rb" "class KojaAT022 < Formula" "new line class name"

# A patch on the old line must not move koja backwards.
make_dist 0.21.4
"$work/bin/generate" 0.21.4 "$work/dist" >/dev/null

assert_eq "$(formula_version koja@0.21)" "0.21.4" "koja@0.21 after its patch"
assert_eq "$(formula_version koja)" "0.22.0" "koja after a patch on the old line"

# A line older than the first line writes nothing.
make_dist 0.20.9
"$work/bin/generate" 0.20.9 "$work/dist" >/dev/null
[ ! -e "$work/Formula/koja@0.20.rb" ] || fail "koja@0.20 must not exist"
assert_eq "$(formula_version koja)" "0.22.0" "koja after a release before the first line"

# A missing sidecar stops the run.
make_dist 0.22.1
rm "$work/dist/koja-v0.22.1-linux-arm64.tar.gz.sha256"
if "$work/bin/generate" 0.22.1 "$work/dist" >/dev/null 2>&1; then
  fail "a missing sidecar must fail"
fi

# The rebuild takes the newest release in each line from the catalog.
mkdir -p "$work/catalog"
jq -n '
  def files(tag): {
    "darwin-arm64": { sha256: (tag + "-darwin") },
    "linux-arm64": { sha256: (tag + "-linux-arm") },
    "linux-x86_64": { sha256: (tag + "-linux-x86") }
  };
  [
    { version: "0.23.0", files: files("c") },
    { version: "0.22.2", files: files("b") },
    { version: "0.22.0", files: files("x") },
    { version: "0.21.9", files: files("a") },
    { version: "0.20.1", files: files("y") }
  ]' >"$work/catalog/index.json"

rm -rf "$work/Formula"
KOJA_CATALOG="file://$work/catalog" "$work/bin/generate" >/dev/null

rebuilt="$(find "$work/Formula" -name '*.rb' -exec basename {} \; | LC_ALL=C sort | tr '\n' ' ')"
assert_eq "$rebuilt" "koja.rb koja@0.21.rb koja@0.22.rb koja@0.23.rb " "rebuilt files"
assert_eq "$(formula_version koja)" "0.23.0" "rebuilt koja"
assert_eq "$(formula_version koja@0.21)" "0.21.9" "rebuilt koja@0.21"
assert_eq "$(formula_version koja@0.22)" "0.22.2" "rebuilt koja@0.22"
assert_contains "$work/Formula/koja@0.22.rb" 'sha256 "b-linux-arm"' "rebuilt sha256"

# A second rebuild over the same catalog must not change anything.
before="$(cd "$work/Formula" && shasum ./* | sort)"
KOJA_CATALOG="file://$work/catalog" "$work/bin/generate" >/dev/null
after="$(cd "$work/Formula" && shasum ./* | sort)"
[ "$before" = "$after" ] || fail "rebuild is not idempotent"

echo "ok"
