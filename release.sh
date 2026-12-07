#!/bin/bash

# 1. Error Handling Setup
# 'set -e' stops the script immediately on any error.
# 'trap' catches the error and prints exactly which line and command failed.
set -e
trap 'echo -e "\n❌ Error: Script failed at line $LINENO while executing command: $BASH_COMMAND"; exit 1' ERR

# Optional: Set your Huawei AppGallery Connect App ID once registered (e.g., "C109876543")
# Leave empty to keep store-linked buttons hidden in the Huawei build.
HUAWEI_APP_ID=""

# 2. Extract and Parse the Current Version
CURRENT_VERSION=$(grep '^version: ' pubspec.yaml | sed -E 's/version: (.*)/\1/' | tr -d '\r')
echo -e "Current full version: \033[1;36m$CURRENT_VERSION\033[0m"

# Extract the base version (x.y.z)
if [[ "$CURRENT_VERSION" =~ ^([0-9]+\.[0-9]+\.[0-9]+) ]]; then
    OLD_BASE="${BASH_REMATCH[1]}"
else
    OLD_BASE="$CURRENT_VERSION"
fi

# Extract the build number (the number after +)
if [[ "$CURRENT_VERSION" =~ \+([0-9]+)$ ]]; then
    OLD_BUILD="${BASH_REMATCH[1]}"
else
    OLD_BUILD=0
fi

# 3. Select Target Store
echo ""
echo "Select target store:"
echo "  1) Google Play"
echo "  2) Huawei AppGallery"
echo "  3) Both (Google Play + Huawei AppGallery)"
read -r -p "Choice [3]: " STORE_CHOICE
STORE_CHOICE="${STORE_CHOICE:-3}"

case "$STORE_CHOICE" in
    1) TARGET_STORES=("google") ;;
    2) TARGET_STORES=("huawei") ;;
    3) TARGET_STORES=("google" "huawei") ;;
    *)
        echo "❌ Error: Invalid store selection '$STORE_CHOICE'. Choose 1, 2, or 3."
        exit 1
        ;;
esac

# 4. Version Bump Decision (both stores share the same versionName+versionCode)
echo ""
read -r -p "Bump version from $CURRENT_VERSION? [Y/n]: " BUMP_CHOICE
BUMP_CHOICE="${BUMP_CHOICE:-Y}"

if [[ "$BUMP_CHOICE" =~ ^[Yy]$ ]]; then
    read -e -i "$OLD_BASE" -p "Enter the base version (Major.Minor.Patch): " NEW_BASE

    if ! [[ "$NEW_BASE" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "❌ Error: Invalid format. Use only numbers and dots (e.g., 1.2.2)."
        exit 1
    fi

    IS_VALID=$(awk -v v1="$NEW_BASE" -v v2="$OLD_BASE" 'BEGIN {
        split(v1, a, "."); split(v2, b, ".");
        for (i=1; i<=3; i++) {
            if (a[i] < b[i]) { print 0; exit; }
            if (a[i] > b[i]) { print 1; exit; }
        }
        print 1; # Equal is valid
    }')

    if [ "$IS_VALID" -eq 0 ]; then
        echo "❌ Error: You cannot decrease the base version below $OLD_BASE."
        exit 1
    fi

    # Both Google Play and Huawei AppGallery require versionCode to strictly increase per store.
    NEW_BUILD=$(( OLD_BUILD + 1 ))
    FINAL_VERSION="${NEW_BASE}+${NEW_BUILD}"

    sed -i "s/^version: $CURRENT_VERSION/version: $FINAL_VERSION/" pubspec.yaml
    echo "✅ pubspec.yaml updated to $FINAL_VERSION."
elif [[ "$BUMP_CHOICE" =~ ^[Nn]$ ]]; then
    NEW_BASE="$OLD_BASE"
    NEW_BUILD="$OLD_BUILD"
    FINAL_VERSION="$CURRENT_VERSION"
    echo "ℹ️ Keeping current version $FINAL_VERSION."
else
    echo "❌ Error: Invalid choice '$BUMP_CHOICE'. Enter Y or n."
    exit 1
fi

echo -e "\nTarget Version: \033[1;32m$FINAL_VERSION\033[0m\n"

# 5. Build Per-Store App Bundles
OUTPUT_DIR="build/app/outputs/bundle/release"
GENERATED_BUNDLES=()

build_store() {
    local store="$1"
    local defines=("--dart-define=STORE=$store")

    if [ "$store" = "huawei" ] && [ -n "$HUAWEI_APP_ID" ]; then
        defines+=("--dart-define=HUAWEI_APP_ID=$HUAWEI_APP_ID")
    fi

    echo "⏳ Building Flutter AppBundle for '$store'..."
    flutter build appbundle "${defines[@]}"

    local dest="${OUTPUT_DIR}/zad_almuslim_${NEW_BASE}_b${NEW_BUILD}_${store}.aab"
    cp "${OUTPUT_DIR}/app-release.aab" "$dest"
    GENERATED_BUNDLES+=("$dest")
    echo "✅ Saved: $dest"
    echo ""
}

for store in "${TARGET_STORES[@]}"; do
    build_store "$store"
done

echo "🎉 Build complete for version $FINAL_VERSION:"
for bundle in "${GENERATED_BUNDLES[@]}"; do
    echo "   • $bundle"
done
