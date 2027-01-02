#!/usr/bin/env bash
# Local equivalent of the "Build" GitHub Actions workflow, for macOS Monterey.
# Run from anywhere inside the repo, as a normal user (sudo is used where needed).
# Uses whichever Xcode is already active on this machine.

set -euo pipefail

LDID_VERSION="v2.1.5-procursus7"

die() { echo "error: $*" >&2; exit 1; }
step() { printf '\n==> %s\n' "$*"; }

[[ $EUID -ne 0 ]] || die "don't run this with sudo (Homebrew refuses to run as root)"
command -v brew >/dev/null || die "Homebrew not found: https://brew.sh"
xcrun --sdk iphoneos --show-sdk-path >/dev/null || die "iOS SDK not found (is full Xcode installed?)"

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

step "Compile ramdisk.dmg"
# sudo resets the environment, so pass PATH through
sudo env "PATH=/usr/local/bin:$PATH" \
    "$(command -v gmake)" -j"$(sysctl -n hw.ncpu)" ramdisk.dmg

step "Collect artifact"
mkdir -p dist
cp ramdisk.dmg dist/ramdisk.dmg
sudo chown "$(id -u):$(id -g)" dist/ramdisk.dmg

echo "Done: $PWD/dist/ramdisk.dmg"
