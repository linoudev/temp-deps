
set -uo pipefail

REPO="linoudev/temp-deps"
ASSET="linou-tool_linux_amd64.tar.gz"
BASE="https://github.com/${REPO}/releases/latest/download"

g="\033[32m"; r="\033[31m"; y="\033[33m"; d="\033[0m"
say(){ printf "%b[linou]%b %s\n" "$g" "$d" "$*"; }
warn(){ printf "%b[linou]%b %s\n" "$y" "$d" "$*"; }
die(){ printf "%b[linou]%b %s\n" "$r" "$d" "$*" >&2; exit 1; }

[ "$(uname -m)" = "x86_64" ] || die "only x86_64 is supported for now (got $(uname -m))"

if [ "$(id -u)" -eq 0 ]; then
  SUDO=""; REAL_HOME="${HOME:-/root}"
elif command -v sudo >/dev/null 2>&1; then
  SUDO="sudo"; REAL_HOME="$HOME"
else
  die "run as root or install sudo"
fi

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

# ---- binary: first writable location (immutable distros: /usr is read-only) ----
BIN=""
for dir in /opt/linou-tool /var/opt/linou-tool /var/lib/linou-tool; do
  if $SUDO mkdir -p "$dir" 2>/dev/null && $SUDO install -m 755 "$tmp/files/eac-tool" "$dir/eac-tool" 2>/dev/null; then
    BIN="$dir/eac-tool"; break
  fi
done
if [ -z "$BIN" ]; then
  udir="$REAL_HOME/.local/share/linou-tool"
  mkdir -p "$udir" 2>/dev/null || true
  if install -m 755 "$tmp/files/eac-tool" "$udir/eac-tool" 2>/dev/null; then
    BIN="$udir/eac-tool"
  fi
fi
[ -n "$BIN" ] || die "could not find a writable install location"
say "binary -> $BIN"

# ---- desktop entry: system dir if writable, else per-user ----
EXECPATH="$BIN"
case "$EXECPATH" in *' '*) EXECPATH="\"$EXECPATH\"";; esac
DESK="[Desktop Entry]
Type=Application
Name=Linou
Comment=HWID framework
Exec=$EXECPATH
Icon=linou-tool
Terminal=false
Categories=Utility;System;
StartupNotify=false"
DESK_WHERE=""
if $SUDO mkdir -p /usr/share/applications 2>/dev/null && \
   printf '%s\n' "$DESK" | $SUDO tee /usr/share/applications/linou-tool.desktop >/dev/null 2>&1; then
  DESK_WHERE="system"
elif mkdir -p "$REAL_HOME/.local/share/applications" 2>/dev/null; then
  :
fi
if [ -z "$DESK_WHERE" ]; then
  udesk="$REAL_HOME/.local/share/applications"
  if mkdir -p "$udesk" 2>/dev/null && printf '%s\n' "$DESK" > "$udesk/linou-tool.desktop" 2>/dev/null; then
    DESK_WHERE="user"
  fi
fi
if [ -n "$DESK_WHERE" ]; then
  say "menu entry -> $DESK_WHERE"
else
  warn "could not write a desktop entry — launch manually: sudo -E $BIN"
fi

# ---- icon: system if writable, else per-user ----
SVG="$tmp/files/linou-tool.svg"
if [ -f "$SVG" ]; then
  if $SUDO mkdir -p /usr/share/icons/hicolor/scalable/apps 2>/dev/null && \
     $SUDO cp -f "$SVG" /usr/share/icons/hicolor/scalable/apps/linou-tool.svg 2>/dev/null; then
    command -v gtk-update-icon-cache >/dev/null 2>&1 && $SUDO gtk-update-icon-cache -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
  else
    uidir="$REAL_HOME/.local/share/icons/hicolor/scalable/apps"
    mkdir -p "$uidir" 2>/dev/null && cp -f "$SVG" "$uidir/linou-tool.svg" 2>/dev/null || warn "could not install icon"
    command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -f "$REAL_HOME/.local/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
fi
if command -v update-desktop-database >/dev/null 2>&1; then
  [ -n "$SUDO" ] && $SUDO update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
  update-desktop-database "$REAL_HOME/.local/share/applications" >/dev/null 2>&1 || true
fi

# ---- browser (optional, best effort) ----
have_browser(){ command -v chromium >/dev/null 2>&1 || command -v chromium-browser >/dev/null 2>&1 || command -v google-chrome >/dev/null 2>&1; }
if ! have_browser; then
  say "installing chromium (optional)..."
  if command -v pacman >/dev/null 2>&1; then $SUDO pacman -Sy --noconfirm --needed chromium >/dev/null 2>&1 || true
  elif command -v apt-get >/dev/null 2>&1; then ( $SUDO apt-get install -y chromium-browser || $SUDO apt-get install -y chromium ) >/dev/null 2>&1 || true
  elif command -v dnf >/dev/null 2>&1; then $SUDO dnf install -y chromium >/dev/null 2>&1 || true
  elif command -v zypper >/dev/null 2>&1; then $SUDO zypper -n install chromium >/dev/null 2>&1 || true
  fi
fi

say "done."
say "launch from your applications menu, or:  sudo -E $BIN"
