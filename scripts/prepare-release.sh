#!/bin/bash
set -euo pipefail

version=${RELEASE_VERSION:-}
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  printf '%s\n' 'Set a version with make release-prepare RELEASE_VERSION=x.y.z.' >&2
  exit 1
fi

current_version=$(tr -d '[:space:]' < VERSION)
if grep -Fq "## [$version]" CHANGELOG.md; then
  if [[ "$current_version" == "$version" ]]; then
    printf 'Version %s already has a changelog section.\n' "$version"
    exit 0
  fi
  printf 'CHANGELOG.md already has a section for %s.\n' "$version" >&2
  exit 1
fi

scratch=$(mktemp -d)
restore=false
cleanup() {
  if $restore; then
    cp "$scratch/VERSION" VERSION
    cp "$scratch/CHANGELOG.md" CHANGELOG.md
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

awk -v version="$version" '
  /^## \[Unreleased\]$/ {
    if (++sections > 1) exit 2
    print
    print ""
    print "## [" version "]"
    unreleased = 1
    next
  }
  /^## / { unreleased = 0 }
  unreleased && /^[[:space:]]*[-*] / { entries++ }
  { print }
  END { if (sections != 1 || entries == 0) exit 2 }
' CHANGELOG.md > "$scratch/next-changelog" || {
  printf '%s\n' 'Add at least one entry under ## [Unreleased] in CHANGELOG.md.' >&2
  exit 1
}

cp VERSION CHANGELOG.md "$scratch/"
restore=true
printf '%s\n' "$version" > VERSION
cp "$scratch/next-changelog" CHANGELOG.md
restore=false
printf 'Prepared %s in VERSION and CHANGELOG.md.\n' "$version"
