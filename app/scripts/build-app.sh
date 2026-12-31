#!/bin/bash
#
# CopyBrain — Build macOS .app bundle + .pkg installer + .dmg
# Usage: ./scripts/build-app.sh
#
# This script:
#   1. Builds universal release binary (arm64 + x86_64) for all Macs
#   2. Creates a proper .app bundle with Info.plist
#   3. Ad-hoc code signs the bundle
#   4. Creates a .pkg installer (installs directly to /Applications)
#   5. Creates a .dmg disk image as an alternative
#

set -euo pipefail

# --- Signing configuration (optional) ---
# Without these, the build is ad-hoc signed and macOS Gatekeeper will warn
# recipients ("unidentified developer" / "cannot verify it is free of malware").
# For a warning-free install you need a paid Apple Developer account:
#   SIGN_IDENTITY      e.g. "Developer ID Application: Your Name (TEAMID)"
#   INSTALLER_IDENTITY e.g. "Developer ID Installer: Your Name (TEAMID)"  (signs the .pkg)
#   NOTARY_PROFILE     keychain profile created once with:
#                      xcrun notarytool store-credentials <name> --apple-id ... --team-id ... --password <app-specific-pw>
SIGN_IDENTITY="${SIGN_IDENTITY:-}"
INSTALLER_IDENTITY="${INSTALLER_IDENTITY:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
if [ -n "${SIGN_IDENTITY}" ]; then
    CODESIGN_ID="${SIGN_IDENTITY}"
    CODESIGN_EXTRA="--timestamp"
else
    CODESIGN_ID="-"
    CODESIGN_EXTRA=""
fi

# --- Configuration ---
APP_NAME="CopyBrain"
BUNDLE_ID="com.avinashbhat.copybrain"
VERSION="1.1.0"
PKG_NAME="${APP_NAME}-${VERSION}.pkg"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
STAGING_DIR=".build/app-staging"
APP_PATH="${STAGING_DIR}/${APP_NAME}.app"

echo "🧠 Building ${APP_NAME} v${VERSION}..."
echo "================================================"

# --- Step 1: Build universal release binary (arm64 + x86_64) ---
echo ""
echo "📦 Step 1: Building universal binary (arm64 + x86_64)..."

# Build for arm64 (Apple Silicon)
echo "  → Building arm64..."
swift build -c release --arch arm64 2>&1 | grep -E "Build complete|error:|warning:" || true

ARM64_BINARY=".build/arm64-apple-macosx/release/${APP_NAME}"
if [ ! -f "${ARM64_BINARY}" ]; then
    echo "❌ arm64 build failed — binary not found"
    exit 1
fi
echo "  ✅ arm64 binary built"

# Build for x86_64 (Intel)
echo "  → Building x86_64..."
swift build -c release --arch x86_64 2>&1 | grep -E "Build complete|error:|warning:" || true

X86_BINARY=".build/x86_64-apple-macosx/release/${APP_NAME}"
if [ ! -f "${X86_BINARY}" ]; then
    echo "❌ x86_64 build failed — binary not found"
    exit 1
fi
echo "  ✅ x86_64 binary built"

# Create universal binary using lipo
echo "  → Creating universal binary..."
UNIVERSAL_BINARY=".build/universal/${APP_NAME}"
mkdir -p ".build/universal"
lipo -create "${ARM64_BINARY}" "${X86_BINARY}" -output "${UNIVERSAL_BINARY}"
echo "  ✅ Universal binary created"

# Verify
echo "  → Architectures: $(lipo -archs "${UNIVERSAL_BINARY}")"

# --- Step 2: Create .app bundle ---
echo ""
echo "📁 Step 2: Creating .app bundle..."

# Remove old staging (chmod first in case code signing made files immutable)
chmod -R u+w "${STAGING_DIR}" 2>/dev/null || true
rm -rf "${STAGING_DIR}"
mkdir -p "${APP_PATH}/Contents/MacOS"
mkdir -p "${APP_PATH}/Contents/Resources"
# Bundle the README so the app's Help menu can open it
cp README.md "${APP_PATH}/Contents/Resources/README.md"

# Copy universal binary
cp "${UNIVERSAL_BINARY}" "${APP_PATH}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_PATH}/Contents/MacOS/${APP_NAME}"

# Copy app icon
if [ -f "CopyBrain/Resources/AppIcon.icns" ]; then
    cp "CopyBrain/Resources/AppIcon.icns" "${APP_PATH}/Contents/Resources/AppIcon.icns"
    echo "  ✅ App icon copied"
else
    echo "  ⚠️  AppIcon.icns not found — generating..."
    swift scripts/generate-icon.swift "${APP_PATH}/Contents/Resources/AppIcon.icns"
fi

# Create Info.plist
cat > "${APP_PATH}/Contents/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>© 2026 - Avinash Bhat</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

# Create PkgInfo
echo -n "APPL????" > "${APP_PATH}/Contents/PkgInfo"

echo "✅ .app bundle created"

# --- Step 3: Code sign ---
echo ""
if [ -n "${SIGN_IDENTITY}" ]; then
    echo "🔏 Step 3: Code signing with Developer ID (hardened runtime + timestamp)..."
else
    echo "🔏 Step 3: Code signing (AD-HOC — recipients will see a Gatekeeper warning)..."
fi

# Sign the app bundle (the single binary is signed as part of it)
codesign --force --sign "${CODESIGN_ID}" ${CODESIGN_EXTRA} \
    --entitlements "CopyBrain/CopyBrain.entitlements" \
    --options runtime \
    "${APP_PATH}"

codesign --verify --deep --strict --verbose=2 "${APP_PATH}"
echo "✅ Code signature verified"

# --- Step 4: Create .pkg installer  ---
echo ""
echo "📦 Step 4: Creating .pkg installer..."

# Remove old pkg if exists
rm -f "${PKG_NAME}"

# Create a clean copy of the .app without macOS extended attributes / AppleDouble (._*) files
# These ._* files can corrupt the .pkg payload and cause install failures
echo "  → Creating clean .app copy for packaging..."
PKG_CLEAN_DIR=".build/pkg-clean"
rm -rf "${PKG_CLEAN_DIR}"
mkdir -p "${PKG_CLEAN_DIR}"

# Use ditto (Apple's tool) which handles extended attributes properly
ditto --noextattr --norsrc "${APP_PATH}" "${PKG_CLEAN_DIR}/${APP_NAME}.app"

# Strip ALL extended attributes recursively from the clean copy
xattr -cr "${PKG_CLEAN_DIR}/${APP_NAME}.app" 2>/dev/null || true

# Remove any AppleDouble / resource fork files
dot_clean -m "${PKG_CLEAN_DIR}" 2>/dev/null || true
find "${PKG_CLEAN_DIR}" -name '._*' -delete 2>/dev/null || true
find "${PKG_CLEAN_DIR}" -name '.DS_Store' -delete 2>/dev/null || true

# Verify clean
echo "  → Verifying no ._ files remain..."
DOTFILES=$(find "${PKG_CLEAN_DIR}" -name '._*' 2>/dev/null | wc -l | tr -d ' ')
if [ "$DOTFILES" -gt 0 ]; then
    echo "  ⚠️  Found ${DOTFILES} ._ files, removing..."
    find "${PKG_CLEAN_DIR}" -name '._*' -exec rm -f {} \; 2>/dev/null || true
fi
echo "  ✅ Clean copy ready"

# Stripping xattrs does not touch _CodeSignature, but verify to be certain
codesign --verify --deep --strict "${PKG_CLEAN_DIR}/${APP_NAME}.app"

# Create a component plist that DISABLES relocation
# Without this, macOS tries to "find" where a previous version was installed
# and moves the new install there (even if it was in the Trash!)
COMPONENT_PLIST="${PKG_CLEAN_DIR}/component.plist"
pkgbuild --analyze --root "${PKG_CLEAN_DIR}" "${COMPONENT_PLIST}" 2>&1

# Modify the component plist to disable relocation
# This ensures the app ALWAYS installs to /Applications regardless of prior installs
/usr/libexec/PlistBuddy -c "Set :0:BundleIsRelocatable false" "${COMPONENT_PLIST}" 2>/dev/null || true

echo "  → Relocation disabled in component plist"

# Build the .pkg with the component plist
pkgbuild \
    --root "${PKG_CLEAN_DIR}" \
    --component-plist "${COMPONENT_PLIST}" \
    --identifier "${BUNDLE_ID}" \
    --version "${VERSION}" \
    --install-location "/Applications" \
    ${INSTALLER_IDENTITY:+--sign "${INSTALLER_IDENTITY}" --timestamp} \
    "${PKG_NAME}" 2>&1

# Clean up
rm -rf "${PKG_CLEAN_DIR}"

echo "✅ .pkg installer created: ${PKG_NAME}"

# --- Step 5: Create .dmg disk image (alternative) ---
echo ""
echo "💿 Step 5: Creating .dmg installer (alternative)..."

DMG_STAGING=".build/dmg-staging"
rm -rf "${DMG_STAGING}"
mkdir -p "${DMG_STAGING}"

# Copy .app to DMG staging (clean of extended attributes)
ditto --noextattr --norsrc "${APP_PATH}" "${DMG_STAGING}/${APP_NAME}.app"
dot_clean -m "${DMG_STAGING}" 2>/dev/null || true
find "${DMG_STAGING}" -name '._*' -delete 2>/dev/null || true
find "${DMG_STAGING}" -name '.DS_Store' -delete 2>/dev/null || true

# Create a symlink to /Applications for drag-and-drop install
ln -s /Applications "${DMG_STAGING}/Applications"
cp README.md "${DMG_STAGING}/README.md"

# Remove old DMG if exists
rm -f "${DMG_NAME}"

# Create DMG
hdiutil create \
    -volname "${APP_NAME} Installer" \
    -srcfolder "${DMG_STAGING}" \
    -ov \
    -format UDZO \
    "${DMG_NAME}" 2>&1

# Clean up staging
rm -rf "${DMG_STAGING}"

if [ -n "${SIGN_IDENTITY}" ]; then
    codesign --force --sign "${SIGN_IDENTITY}" --timestamp "${DMG_NAME}"
fi

# --- Step 6: Notarize + staple (only with Developer ID + NOTARY_PROFILE) ---
if [ -n "${SIGN_IDENTITY}" ] && [ -n "${NOTARY_PROFILE}" ]; then
    echo ""
    echo "🛡️  Step 6: Notarizing (this can take a few minutes)..."
    for ARTIFACT in "${DMG_NAME}" "${PKG_NAME}"; do
        xcrun notarytool submit "${ARTIFACT}" --keychain-profile "${NOTARY_PROFILE}" --wait
        xcrun stapler staple "${ARTIFACT}"
        xcrun stapler validate "${ARTIFACT}"
    done
    echo "✅ Notarized and stapled — opens without Gatekeeper warnings"
else
    echo ""
    echo "⚠️  NOT notarized. Recipients will get a Gatekeeper warning."
    echo "    Set SIGN_IDENTITY, INSTALLER_IDENTITY and NOTARY_PROFILE (see top of script) to fix."
fi

echo ""
echo "================================================"
echo "✅ Build complete!"
echo ""
echo "📦 App bundle:    ${APP_PATH}"
echo "📦 PKG installer: $(pwd)/${PKG_NAME}"
echo "💿 DMG installer: $(pwd)/${DMG_NAME}"
echo "🏗️  Architectures: $(lipo -archs "${APP_PATH}/Contents/MacOS/${APP_NAME}")"
echo ""
if [ -z "${SIGN_IDENTITY}" ] || [ -z "${NOTARY_PROFILE}" ]; then
    echo "Unsigned/ad-hoc build. On the recipient's Mac, first launch needs one of:"
    echo "  • System Settings → Privacy & Security → \"Open Anyway\" (macOS 15+), or right-click → Open (older macOS)"
    echo "  • xattr -dr com.apple.quarantine /Applications/CopyBrain.app"
fi
echo "After launch, grant Accessibility permission, then press ⇧⌘V."
