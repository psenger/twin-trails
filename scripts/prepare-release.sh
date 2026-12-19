#!/bin/bash
set -euo pipefail

current_version=$(tr -d '[:space:]' < VERSION)
if [[ ! $current_version =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  printf 'Invalid current VERSION file: %s\n' "$current_version" >&2
  exit 1
fi
cur_major=${BASH_REMATCH[1]}
cur_minor=${BASH_REMATCH[2]}
cur_patch=${BASH_REMATCH[3]}

bump=${RELEASE_BUMP:-}
requested=${RELEASE_VERSION:-}

if [[ -z $bump && ( $requested == patch || $requested == minor || $requested == major ) ]]; then
  bump=$requested
  requested=''
fi

if [[ -n $bump && -n $requested ]]; then
  printf '%s\n' 'Set either RELEASE_BUMP (patch|minor|major) or RELEASE_VERSION (x.y.z), not both.' >&2
  exit 1
fi

if [[ -n $bump ]]; then
  case "$bump" in
    major) version="$((cur_major + 1)).0.0" ;;
    minor) version="${cur_major}.$((cur_minor + 1)).0" ;;
    patch) version="${cur_major}.${cur_minor}.$((cur_patch + 1))" ;;
    *)
      printf 'Invalid RELEASE_BUMP "%s". Use patch, minor, or major.\n' "$bump" >&2
      exit 1
      ;;
  esac
else
  version=$requested
fi

if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  printf '%s\n' 'Set a version with make release-prepare RELEASE_BUMP=patch|minor|major or RELEASE_VERSION=x.y.z.' >&2
  exit 1
fi

version_swift_files=(
  "Sources/TwinTrailsEngine/TwinTrailsEngine.swift"
  "Sources/TwinTrailsAI/TwinTrailsAI.swift"
)

scratch=$(mktemp -d)
restore=false
cleanup() {
  if $restore; then
    cp "$scratch/VERSION" VERSION
    cp "$scratch/CHANGELOG.md" CHANGELOG.md
    for idx in "${!version_swift_files[@]}"; do
      cp "$scratch/swift-$idx" "${version_swift_files[$idx]}"
    done
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Backup all files that will be updated.
cp VERSION "$scratch/VERSION"
cp CHANGELOG.md "$scratch/CHANGELOG.md"
for idx in "${!version_swift_files[@]}"; do
  file=${version_swift_files[$idx]}
  if [[ ! -f $file ]]; then
    printf 'Missing expected version file: %s\n' "$file" >&2
    exit 1
  fi
  cp "$file" "$scratch/swift-$idx"
done

sync_swift_versions() {
  for idx in "${!version_swift_files[@]}"; do
    local file=${version_swift_files[$idx]}
    local out="$scratch/next-swift-$idx"
    awk -v ver="$version" '
      /public static let version = "/ {
        sub(/public static let version = "[^"]*"/, "public static let version = \"" ver "\"")
        updated++
      }
      { print }
      END { if (updated != 1) exit 2 }
    ' "$file" > "$out" || {
      printf 'Failed to update version constant in %s\n' "$file" >&2
      exit 1
    }
    cp "$out" "$file"
  done
}

# If this exact version is already cut in CHANGELOG.md and VERSION, still sync code version files.
if grep -Fq "## [$version]" CHANGELOG.md; then
  if [[ "$current_version" == "$version" ]]; then
    restore=true
    sync_swift_versions
    restore=false
    printf 'Synced code version files to %s (VERSION and CHANGELOG.md already contain %s).\n' "$version" "$version"
    exit 0
  fi
  printf 'CHANGELOG.md already has a section for %s.\n' "$version" >&2
  exit 1
fi

# Check whether ## [Unreleased] already contains manual bullet entries.
has_unreleased_entries=false
if awk '
  /^## \[Unreleased\]$/ { unreleased = 1; next }
  /^## / { unreleased = 0 }
  unreleased && /^[[:space:]]*[-*] / { found = 1 }
  END { exit(found ? 0 : 1) }
' CHANGELOG.md; then
  has_unreleased_entries=true
fi

if $has_unreleased_entries; then
  awk -v version="$version" '
    /^## \[Unreleased\]$/ {
      if (++sections > 1) exit 2
      print
      print ""
      print "## [" version "]"
      next
    }
    { print }
    END { if (sections != 1) exit 2 }
  ' CHANGELOG.md > "$scratch/next-changelog" || {
    printf '%s\n' 'CHANGELOG.md must contain exactly one ## [Unreleased] heading.' >&2
    exit 1
  }
else
  # Auto-generate bullet entries from git log since the latest v* tag (or full history if none).
  last_tag=$(git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || true)
  if [[ -n $last_tag ]]; then
    log_range="${last_tag}..HEAD"
  else
    log_range="HEAD"
  fi

  git log "$log_range" --no-merges --pretty=format:'- %s' \
    | grep -vE '^- (Prepare release |first commit$)' \
    > "$scratch/auto-notes.txt" || true

  if [[ ! -s "$scratch/auto-notes.txt" ]]; then
    printf '%s\n' 'No commits found to generate changelog notes. Add at least one entry under ## [Unreleased] in CHANGELOG.md.' >&2
    exit 1
  fi

  awk -v version="$version" -v notes_file="$scratch/auto-notes.txt" '
    /^## \[Unreleased\]$/ {
      if (++sections > 1) exit 2
      print
      print ""
      print "## [" version "]"
      print ""
      while ((getline line < notes_file) > 0) {
        print line
      }
      close(notes_file)
      next
    }
    { print }
    END { if (sections != 1) exit 2 }
  ' CHANGELOG.md > "$scratch/next-changelog" || {
    printf '%s\n' 'CHANGELOG.md must contain exactly one ## [Unreleased] heading.' >&2
    exit 1
  }
fi

restore=true
printf '%s\n' "$version" > VERSION
cp "$scratch/next-changelog" CHANGELOG.md
sync_swift_versions
restore=false

if $has_unreleased_entries; then
  printf 'Prepared %s in VERSION, CHANGELOG.md, and Swift module files.\n' "$version"
else
  printf 'Prepared %s in VERSION, auto-generated CHANGELOG.md from git log, and synced Swift module files.\n' "$version"
fi
