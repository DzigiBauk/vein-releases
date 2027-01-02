#!/bin/sh
# Installs Vein's panel on this server: downloads Vein, checks its signature and version, puts the program and its
# signature in place, and starts the setup, which asks before it changes anything else. Running it again updates
# Vein. On a relay or machine it updates that server instead.
# Relays and machines join with the command the panel shows.
# usage: curl -fsSL https://raw.githubusercontent.com/DzigiBauk/vein-releases/main/install.sh | sudo sh
# Options for `vein master setup` go after it: ... | sudo sh -s -- --url https://vein.example.com
set -eu
VERSION=0.1.0-beta.2
FROM="https://github.com/DzigiBauk/vein-releases/releases/download/v$VERSION"
KEY='-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE4Hun5rotfyH43RPoE3lQUZEKCGAR
36XwXk5otrgceDFNFX6+Qwfeopc97YELDYdiWaTgr3AZwx57ZsBqKQCv2w==
-----END PUBLIC KEY-----'
BIN=/usr/local/bin/vein

stop() { echo "$*" >&2; exit 1; }

# Whether version $1 is newer than $2. sort -V puts what has a ~ before the same without it, as 0.2.0-beta.1 comes
# before 0.2.0.
newer() {
  [ "$1" != "$2" ] && [ "$(printf '%s\n' "$1" "$2" | tr - '~' | sort -V | tail -n 1)" = "$(echo "$1" | tr - '~')" ]
}

# In a function, so that half a download of this script does nothing.
main() {
  [ "$(uname -s)" = Linux ] || stop "Vein needs 64-bit x86 or ARM Linux, and this is $(uname -s) $(uname -m)."
  case "$(uname -m)" in
    x86_64) file=vein ;;
    aarch64) file=vein-arm64 ;;
    *) stop "Vein needs 64-bit x86 or ARM Linux, and this is $(uname -s) $(uname -m)." ;;
  esac
  [ "$(id -u)" = 0 ] || stop "This needs root: put sudo before sh."
  role=''
  for r in relay machine; do
    [ ! -e "/etc/systemd/system/vein-$r.service" ] || role=$r
  done
  if [ -n "$role" ] && [ "$#" -gt 0 ]; then
    stop "This server is a Vein $role. The panel needs a server of its own. Nothing was changed."
  fi
  for tool in curl openssl; do command -v $tool > /dev/null 2>&1 || stop "This needs $tool. Install it and try again."; done

  if [ -n "$role" ]; then
    echo "This server is a Vein $role. Updating it to $VERSION."
    if [ -x "$BIN" ]; then
      current=$("$BIN" version 2> /dev/null) || current=''
      if [ -n "$current" ] && newer "$current" "$VERSION"; then
        stop "This server runs Vein $current, which is newer than $VERSION. Nothing was changed."
      fi
    fi
  else
    echo "Downloading Vein $VERSION"
  fi

  tmp=$(mktemp -d "$(dirname "$BIN")/.vein.XXXXXX")
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/vein" "$FROM/$file" || stop "Couldn't download $FROM/$file"
  curl -fsSL -o "$tmp/vein.sig" "$FROM/$file.sig" || stop "Couldn't download $FROM/$file.sig"
  echo "$KEY" > "$tmp/key"
  openssl dgst -sha256 -verify "$tmp/key" -signature "$tmp/vein.sig" "$tmp/vein" > /dev/null 2>&1 ||
    stop "The download's signature is wrong, so it wasn't installed."
  chmod 755 "$tmp/vein"; chmod 644 "$tmp/vein.sig"
  got=$("$tmp/vein" version 2> /dev/null) || stop "Vein doesn't run on this system. It needs 64-bit x86 or ARM Linux: Ubuntu 22.04, Debian 12 or newer."
  if [ "$got" != "$VERSION" ]; then
    stop "The downloaded program says it is ${got:-nothing}, not $VERSION, so it wasn't installed."
  fi
  sync "$tmp/vein" || true
  sync "$tmp/vein.sig" || true
  if [ -n "$role" ]; then
    rm -f "$BIN.sig"
    sync "$(dirname "$BIN")" || true
    mv -f "$tmp/vein" "$BIN"
    sync "$(dirname "$BIN")" || true
    rm -rf "$tmp"
    status=0
    "$BIN" "$role" setup || status=$?
    systemctl restart "vein-$role" || stop "Vein $VERSION is installed, but restarting vein-$role failed. See: systemctl status vein-$role"
    exit "$status"
  fi
  rm -f "$BIN.sig"
  sync "$(dirname "$BIN")" || true
  mv -f "$tmp/vein" "$BIN"
  sync "$(dirname "$BIN")" || true
  mv -f "$tmp/vein.sig" "$BIN.sig"
  sync "$(dirname "$BIN")" || true
  rm -rf "$tmp"

  "$BIN" master setup "$@"
}
main "$@"
