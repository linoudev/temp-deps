
set -euo pipefail

REPO="linoudev/temp-deps"
ASSET="linou-tool_amd64.zip"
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
elif command -v wget >/dev/null 2>&1; then
  wget -qO "$tmp/$ASSET" "$url" || die "download failed: $url"
elif command -v python3 >/dev/null 2>&1; then
  python3 -c "import urllib.request,sys; open(sys.argv[2],'wb').write(urllib.request.urlopen(sys.argv[1]).read())" "$url" "$tmp/$ASSET" || die "download failed: $url"
else
  die "need curl, wget or python3 to download"
fi
[ -s "$tmp/$ASSET" ] || die "empty download from $url"

say "extracting..."
if command -v unzip >/dev/null 2>&1; then
  unzip -oq "$tmp/$ASSET" -d "$tmp" || die "unzip failed"
elif command -v python3 >/dev/null 2>&1; then
  python3 -m zipfile -e "$tmp/$ASSET" "$tmp" || die "extract failed"
else
  die "need unzip or python3 to extract"
fi
DEB="$(ls "$tmp"/*.deb 2>/dev/null | head -1)"
[ -n "$DEB" ] && [ -s "$DEB" ] || die "no .deb inside the zip"

say "installing (this needs your password)..."
if command -v apt-get >/dev/null 2>&1; then
  $SUDO apt-get install -y "$DEB" >/dev/null 2>&1 \
    || $SUDO dpkg -i "$DEB" \
    || die "install failed"
else
  $SUDO dpkg -i "$DEB" || die "dpkg not available / install failed"
fi

say "done — open 'Linou' from your applications menu."
