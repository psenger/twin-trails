#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Twin Trails"
EXEC_NAME="TwinTrailsApp"
BUNDLE_ID="${BUNDLE_ID:-dev.psenger.TwinTrails}"
BUILD_CONFIG="${1:-release}"
APP_VERSION="${APP_VERSION:-$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")}"
BUILD_NUMBER="${BUILD_NUMBER:-$(date +%Y%m%d.%H%M)}"
BUILT_AT="${BUILT_AT:-$(LC_ALL=C date '+%-d %b %Y at %H:%M')}"
OUTPUT_DIR="${OUTPUT_DIR:-${ROOT_DIR}/build}"
UNIVERSAL="${UNIVERSAL:-0}"
SIGNING_IDENTITY="${SIGNING_IDENTITY:--}"
SKIP_SIGNING="${SKIP_SIGNING:-0}"

BUILD_ARGS=(-c "${BUILD_CONFIG}")
if [[ -n "${SWIFT_BUILD_FLAGS:-}" ]]; then
    read -r -a EXTRA_FLAGS <<< "${SWIFT_BUILD_FLAGS}"
    BUILD_ARGS+=("${EXTRA_FLAGS[@]}")
fi

if [[ "${UNIVERSAL}" == "1" ]]; then
    BUILD_ARGS+=(--arch arm64 --arch x86_64)
fi

echo "Building ${EXEC_NAME} (${BUILD_CONFIG}, version ${APP_VERSION}${UNIVERSAL:+, universal=${UNIVERSAL}})..."
cd "${ROOT_DIR}"
swift build "${BUILD_ARGS[@]}" --product "${EXEC_NAME}"

BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"
EXECUTABLE="${BIN_DIR}/${EXEC_NAME}"
if [[ ! -f "${EXECUTABLE}" ]]; then
    echo "Error: Executable not found at ${EXECUTABLE}" >&2
    exit 1
fi

APP_BUNDLE="${OUTPUT_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${EXECUTABLE}" "${MACOS_DIR}/${EXEC_NAME}"
chmod +x "${MACOS_DIR}/${EXEC_NAME}"

# Copy macOS App Icon if present
if [[ -f "${ROOT_DIR}/Resources/AppIcon/AppIcon.icns" ]]; then
    cp "${ROOT_DIR}/Resources/AppIcon/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
fi

# Copy SwiftPM resource bundles (TwinTrailsUI_TwinTrailsUI.bundle, etc.)
shopt -s nullglob
for bundle in "${BIN_DIR}"/*.bundle; do
    cp -R "${bundle}" "${RESOURCES_DIR}/"
done
shopt -u nullglob

# Write standard macOS bundle PkgInfo
printf 'APPL????' > "${CONTENTS_DIR}/PkgInfo"

cat > "${CONTENTS_DIR}/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleAlternateNames</key>
    <array>
        <string>TwinTrails</string>
    </array>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${EXEC_NAME}</string>
    <key>CFBundleGetInfoString</key>
    <string>${APP_NAME} ${APP_VERSION} — A Journey for Two</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleSignature</key>
    <string>????</string>
    <key>CFBundleSpokenName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleSupportedPlatforms</key>
    <array>
        <string>MacOSX</string>
    </array>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.board-games</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>MDItemKeywords</key>
    <string>Twin Trails,TwinTrails,Board Game,Strategy Game,Two Player,Solo AI,Japanese Board Game</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 Philip Senger</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>TwinTrailsBuilt</key>
    <string>${BUILT_AT}</string>
</dict>
</plist>
PLIST

if [[ "${SKIP_SIGNING}" != "1" ]]; then
    if [[ "${SIGNING_IDENTITY}" == "-" ]]; then
        codesign --force --sign - "${APP_BUNDLE}" >/dev/null 2>&1 || true
    else
        if [[ -d "${CONTENTS_DIR}/Frameworks" ]]; then
            find "${CONTENTS_DIR}/Frameworks" -depth \( -name "*.framework" -o -name "*.dylib" -o -name "*.xpc" -o -name "*.app" \) -print0 | \
                while IFS= read -r -d '' nested; do
                    codesign --force --options runtime --timestamp --sign "${SIGNING_IDENTITY}" "${nested}"
                done
        fi
        codesign --force --options runtime --timestamp --sign "${SIGNING_IDENTITY}" "${APP_BUNDLE}"
        codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"
    fi
fi

touch "${APP_BUNDLE}"
echo "Created app bundle at: ${APP_BUNDLE}"
