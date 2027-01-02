#!/usr/bin/env bash
# Local equivalent of the "Build" GitHub Actions workflow, for macOS Monterey.
# Run from anywhere inside the repo, as a normal user (sudo is used where needed).
# Needs only the Command Line Tools; downloads an iOS SDK if none is found.

set -euo pipefail

LDID_VERSION="v2.1.5-procursus7"
IOS_SDK_VERSION="16.5"

die() { echo "error: $*" >&2; exit 1; }
step() { printf '\n==> %s\n' "$*"; }

[[ $EUID -ne 0 ]] || die "don't run this with sudo (Homebrew refuses to run as root)"
command -v brew >/dev/null || die "Homebrew not found: https://brew.sh"
xcrun --find clang >/dev/null || die "Command Line Tools not found: xcode-select --install"

step "Install packages"
for pkg in make autoconf automake pkg-config gnu-sed coreutils; do
    brew list --versions "$pkg" >/dev/null || brew install "$pkg"
done

step "Install ldid"
if ! command -v ldid >/dev/null; then
    case "$(uname -m)" in
        x86_64) ldid_asset="ldid_macosx_x86_64" ;;
        arm64)  ldid_asset="ldid_macosx_arm64" ;;
        *)      die "unsupported architecture: $(uname -m)" ;;
    esac
    tmp="$(mktemp -d)"
    curl -fL -o "$tmp/ldid" \
        "https://github.com/ProcursusTeam/ldid/releases/download/$LDID_VERSION/$ldid_asset"
    sudo mkdir -p /usr/local/bin
    sudo install -m755 "$tmp/ldid" /usr/local/bin/ldid
    rm -rf "$tmp"
fi

step "Set up iOS SDK"
BUILD_PATH="/usr/local/bin:$PATH"
if ! xcrun --sdk iphoneos --show-sdk-path >/dev/null 2>&1; then
    # Command Line Tools ship no iOS SDK, so use the one from theos/sdks
    sdk_name="iPhoneOS${IOS_SDK_VERSION}.sdk"
    sdk_repo="$HOME/.ios-sdks"
    export IOS_SDK="$sdk_repo/$sdk_name"
    if [[ ! -f "$IOS_SDK/SDKSettings.plist" ]]; then
        rm -rf "$sdk_repo"
        git clone --depth 1 --filter=blob:none --sparse https://github.com/theos/sdks "$sdk_repo"
        git -C "$sdk_repo" sparse-checkout set "$sdk_name"
    fi
    [[ -f "$IOS_SDK/SDKSettings.plist" ]] || die "failed to download $sdk_name"

    # xcrun wrapper: swaps the "iphoneos" SDK name for the downloaded SDK's path
    shim_dir="$(mktemp -d)"
    trap 'rm -rf "$shim_dir"' EXIT
    cat > "$shim_dir/xcrun" <<'SHIM'
#!/bin/bash
args=()
prev=""
for arg in "$@"; do
    if [[ "$prev" =~ ^--?sdk$ && "$arg" == "iphoneos" ]]; then
        args+=("$IOS_SDK")
    else
        args+=("$arg")
    fi
    prev="$arg"
done
exec /usr/bin/xcrun "${args[@]}"
SHIM
    chmod +x "$shim_dir/xcrun"
    BUILD_PATH="$shim_dir:$BUILD_PATH"
fi

step "Compile ramdisk.dmg"
# sudo resets the environment, so pass PATH and IOS_SDK through
sudo env "PATH=$BUILD_PATH" "IOS_SDK=${IOS_SDK:-}" \
    "$(command -v gmake)" -j"$(sysctl -n hw.ncpu)" ramdisk.dmg

step "Collect artifact"
mkdir -p dist
cp ramdisk.dmg dist/ramdisk.dmg
sudo chown "$(id -u):$(id -g)" dist/ramdisk.dmg

echo "Done: $PWD/dist/ramdisk.dmg"
