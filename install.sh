#!/bin/sh
# Installs Vein's panel on this server: downloads Vein, checks its signature, and starts the setup, which asks before
# it changes anything. Running it again updates Vein. Relays and machines join with the command the panel shows.
# usage: curl -fsSL https://raw.githubusercontent.com/DzigiBauk/vein-releases/main/install.sh | sudo sh -s -- ADDRESS
# ADDRESS is the panel's, such as vein.example.com. What follows it goes to: vein master setup
set -eu
VERSION=0.1.0-beta.1
FROM="https://github.com/DzigiBauk/vein-releases/releases/download/v$VERSION"
KEY='-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE4Hun5rotfyH43RPoE3lQUZEKCGAR
36XwXk5otrgceDFNFX6+Qwfeopc97YELDYdiWaTgr3AZwx57ZsBqKQCv2w==
-----END PUBLIC KEY-----'
BIN=/usr/local/bin/vein

stop() { echo "$*" >&2; exit 1; }

# In a function, so that half a download of this script does nothing.
main() {
  address="${1:-}"; [ $# = 0 ] || shift
  address="${address#https://}"; address="${address%/}"
  case "$address" in
    ""|-*) stop "Say what the panel's address will be: sh -s -- vein.example.com" ;;
    *[!A-Za-z0-9.-]*) stop "$address isn't an address like vein.example.com" ;;
  esac
  [ "$(uname -s) $(uname -m)" = "Linux x86_64" ] || stop "Vein needs 64-bit x86 Linux, and this is $(uname -s) $(uname -m)."
  [ "$(id -u)" = 0 ] || stop "This needs root: put sudo before sh."
  for role in relay machine; do
    [ ! -e "/etc/systemd/system/vein-$role.service" ] || stop "This server is a Vein $role. The panel needs a server of its own. Nothing was changed."
  done
  for tool in curl openssl; do command -v $tool > /dev/null 2>&1 || stop "This needs $tool. Install it and try again."; done

  tmp=$(mktemp -d "$(dirname "$BIN")/.vein.XXXXXX")
  trap 'rm -rf "$tmp"' EXIT
  echo "Downloading Vein $VERSION"
  curl -fsSL -o "$tmp/vein" "$FROM/vein" || stop "Couldn't download $FROM/vein"
  curl -fsSL -o "$tmp/vein.sig" "$FROM/vein.sig" || stop "Couldn't download $FROM/vein.sig"
  echo "$KEY" > "$tmp/key"
  openssl dgst -sha256 -verify "$tmp/key" -signature "$tmp/vein.sig" "$tmp/vein" > /dev/null 2>&1 ||
    stop "The download's signature is wrong, so it wasn't installed."
  chmod 755 "$tmp/vein"; chmod 644 "$tmp/vein.sig"
  "$tmp/vein" version > /dev/null 2>&1 || stop "Vein doesn't run on this system. It needs Ubuntu 22.04, Debian 12 or newer."
  mv -f "$tmp/vein" "$BIN"; mv -f "$tmp/vein.sig" "$BIN.sig"
  rm -rf "$tmp"

  # The relay and the machines look for the master at the same name, unless told otherwise.
  case " $* " in *" --link-host "*) ;; *) set -- --link-host "$address" "$@" ;; esac
  "$BIN" master setup --url "https://$address" "$@"
}
main "$@"
