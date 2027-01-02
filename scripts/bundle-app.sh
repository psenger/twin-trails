#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Twin Trails"
EXEC_NAME="TwinTrailsApp"
BUNDLE_ID="${BUNDLE_ID:-dev.psenger.TwinTrails}"
BUILD_CONFIG="${1:-release}"
APP_VERSION="${APP_VERSION:-$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")}"
BUILD_NUMBER="${BUILD_NUMBER:-$(git -C "${ROOT_DIR}" rev-list --count HEAD 2>/dev/null || echo 1)}"
BUILT_AT="${BUILT_AT:-$(LC_ALL=C date '+%-d %b %Y at %H:%M')}"
OUTPUT_DIR="${OUTPUT_DIR:-${ROOT_DIR}/build}"
UNIVERSAL="${UNIVERSAL:-0}"
SIGNING_IDENTITY="${SIGNING_IDENTITY:--}"
SKIP_SIGNING="${SKIP_SIGNING:-0}"
SPARKLE_FEED_URL="${SPARKLE_FEED_URL:-https://github.com/psenger/twin-trails/releases/latest/download/appcast.xml}"
SPARKLE_PUBLIC_ED_KEY="${SPARKLE_PUBLIC_ED_KEY:-OehnNYBSfu5qETn95IzqjqhZAYkJ2DJvIwsC8Ej/TFM=}"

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

# Embed Sparkle.framework and ensure runtime search path includes Contents/Frameworks
SPARKLE_SRC=""
if [[ -d "${BIN_DIR}/Sparkle.framework" ]]; then
    SPARKLE_SRC="${BIN_DIR}/Sparkle.framework"
elif [[ -d "${ROOT_DIR}/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework" ]]; then
    SPARKLE_SRC="${ROOT_DIR}/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
fi
if [[ -n "${SPARKLE_SRC}" ]]; then
    mkdir -p "${CONTENTS_DIR}/Frameworks"
    ditto "${SPARKLE_SRC}" "${CONTENTS_DIR}/Frameworks/Sparkle.framework"
    if ! otool -l "${MACOS_DIR}/${EXEC_NAME}" | grep -q "@executable_path/../Frameworks"; then
        install_name_tool -add_rpath "@executable_path/../Frameworks" "${MACOS_DIR}/${EXEC_NAME}"
    fi
fi

# Write standard macOS bundle PkgInfo
printf 'APPL????' > "${CONTENTS_DIR}/PkgInfo"

cat > "${CONTENTS_DIR}/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${EXEC_NAME}</string>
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
    <key>CFBundleSupportedPlatforms</key>
    <array>
        <string>MacOSX</string>
    </array>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.games</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 Philip Senger</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSRequiresAquaSystemAppearance</key>
    <true/>
    <key>SUAutomaticallyUpdate</key>
    <true/>
    <key>SUEnableAutomaticChecks</key>
    <true/>
    <key>SUFeedURL</key>
    <string>${SPARKLE_FEED_URL}</string>
    <key>SUPublicEDKey</key>
    <string>${SPARKLE_PUBLIC_ED_KEY}</string>
    <key>TwinTrailsBuilt</key>
    <string>${BUILT_AT}</string>
</dict>
</plist>
PLIST

if [[ "${SKIP_SIGNING}" != "1" ]]; then
    sign_flags=(--force)
    if [[ "${SIGNING_IDENTITY}" != "-" ]]; then
        sign_flags+=(--options runtime --timestamp)
    fi
    sign_item() {
        codesign "${sign_flags[@]}" --sign "${SIGNING_IDENTITY}" "$1"
    }

    if [[ -d "${CONTENTS_DIR}/Frameworks/Sparkle.framework" ]]; then
        SPARKLE_FW="${CONTENTS_DIR}/Frameworks/Sparkle.framework"
        while IFS= read -r -d '' xpc; do sign_item "${xpc}"; done < <(find "${SPARKLE_FW}" -name "*.xpc" -print0)
        while IFS= read -r -d '' helper; do sign_item "${helper}"; done < <(find "${SPARKLE_FW}" -name "Updater.app" -print0)
        while IFS= read -r -d '' autoupdate; do sign_item "${autoupdate}"; done < <(find "${SPARKLE_FW}" -name "Autoupdate" -type f -print0)
        sign_item "${SPARKLE_FW}"
    elif [[ -d "${CONTENTS_DIR}/Frameworks" ]]; then
        find "${CONTENTS_DIR}/Frameworks" -depth \( -name "*.framework" -o -name "*.dylib" -o -name "*.xpc" -o -name "*.app" \) -print0 | \
            while IFS= read -r -d '' nested; do
                sign_item "${nested}"
            done
    fi

    if [[ "${SIGNING_IDENTITY}" == "-" ]]; then
        sign_item "${APP_BUNDLE}" >/dev/null 2>&1 || true
    else
        sign_item "${APP_BUNDLE}"
        codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"
    fi
fi

touch "${APP_BUNDLE}"
echo "Created app bundle at: ${APP_BUNDLE}"
