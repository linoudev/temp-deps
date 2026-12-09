#!/usr/bin/env bash
# Linou installer — downloads the latest .deb from GitHub Releases and installs it.
#
# How to host it:
#   1. create a GitHub repo (e.g. youruser/linou)
#   2. commit this file as install.sh
#   3. create a Release and upload the .deb as an asset named
#      EXACTLY:  linou-tool_amd64.deb
#   4. set REPO below to youruser/linou
#
# People then run:
#   curl -fsSL https://raw.githubusercontent.com/youruser/linou/main/install.sh | bash
#
# (or download install.sh and run:  bash install.sh)
set -euo pipefail

REPO="linoudev/temp-deps"                     # <-- CHANGE: youruser/linou
ASSET="linou-tool_amd64.deb"    # <-- must match the Release asset name
BASE="https://github.com/${REPO}/releases/latest/download"

g="\033[32m"; r="\033[31m"; d="\033[0m"
say(){ printf "%b[linou]%b %s\n" "$g" "$d" "$*"; }
die(){ printf "%b[linou]%b %s\n" "$r" "$d" "$*" >&2; exit 1; }

[ "$(uname -m)" = "x86_64" ] || die "only x86_64 is supported for now (got $(uname -m))"

if [ "$(id -u)" -eq 0 ]; then SUDO=""
elif command -v sudo >/dev/null 2>&1; then SUDO="sudo"
else die "run as root or install sudo"; fi

say "downloading latest build..."
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
url="${BASE}/${ASSET}"
if command -v curl >/dev/null 2>&1; then
  curl -fL --retry 3 "$url" -o "$tmp/$ASSET" || die "download failed: $url"
else
  command -v wget >/dev/null 2>&1 || die "need curl or wget"
  wget -qO "$tmp/$ASSET" "$url" || die "download failed: $url"
fi
[ -s "$tmp/$ASSET" ] || die "empty download from $url"

say "installing (this needs your password)..."
if command -v apt-get >/dev/null 2>&1; then
  $SUDO apt-get install -y "$tmp/$ASSET" >/dev/null 2>&1 \
    || $SUDO dpkg -i "$tmp/$ASSET" \
    || die "install failed"
else
  $SUDO dpkg -i "$tmp/$ASSET" || die "dpkg not available / install failed"
fi

say "done — open 'Linou' from your applications menu."
