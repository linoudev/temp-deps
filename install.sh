
set -euo pipefail

REPO="linoudev/temp-deps"
ASSET="linou-tool_linux_amd64.tar.gz"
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
mkdir -p "$tmp/files"
tar xzf "$tmp/$ASSET" -C "$tmp/files" 2>/dev/null \
  || tar xzf "$tmp/$ASSET" -C "$tmp/files" || die "extract failed"
[ -f "$tmp/files/eac-tool" ] || die "binary missing in archive"

say "installing (this needs your password)..."
$SUDO mkdir -p /opt/linou-tool /usr/share/applications /usr/share/icons/hicolor/scalable/apps
$SUDO install -m 755 "$tmp/files/eac-tool" /opt/linou-tool/eac-tool || die "install binary failed"
if [ -f "$tmp/files/linou-tool.desktop" ]; then
  $SUDO install -m 644 "$tmp/files/linou-tool.desktop" /usr/share/applications/linou-tool.desktop || true
fi
if [ -f "$tmp/files/linou-tool.svg" ]; then
  $SUDO install -m 644 "$tmp/files/linou-tool.svg" /usr/share/icons/hicolor/scalable/apps/linou-tool.svg || true
fi
command -v gtk-update-icon-cache >/dev/null 2>&1 && $SUDO gtk-update-icon-cache -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
command -v update-desktop-database >/dev/null 2>&1 && $SUDO update-desktop-database /usr/share/applications >/dev/null 2>&1 || true

# browser (best effort, per distro)
have_browser(){ command -v chromium >/dev/null 2>&1 || command -v chromium-browser >/dev/null 2>&1 || command -v google-chrome >/dev/null 2>&1; }
if ! have_browser; then
  say "installing chromium..."
  if command -v pacman >/dev/null 2>&1; then
    $SUDO pacman -Sy --noconfirm --needed chromium >/dev/null 2>&1 || true
  elif command -v apt-get >/dev/null 2>&1; then
    ( $SUDO apt-get install -y chromium-browser || $SUDO apt-get install -y chromium ) >/dev/null 2>&1 || true
  elif command -v dnf >/dev/null 2>&1; then
    $SUDO dnf install -y chromium >/dev/null 2>&1 || true
  elif command -v zypper >/dev/null 2>&1; then
    $SUDO zypper -n install chromium >/dev/null 2>&1 || true
  fi
fi

say "done — open 'Linou' from your applications menu."
