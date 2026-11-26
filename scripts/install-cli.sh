#!/usr/bin/env bash
# Downloads the pinned breakwater CLI release for this runner, verifies it
# against the release's checksums.txt, and prints the directory holding the
# binary on stdout (all other output goes to stderr).
#
# Usage: install-cli.sh <cli-version, e.g. v0.3.0> <install dir>
# Env:   BREAKWATER_CLI_DOWNLOAD_BASE overrides the download location (tests
#        point it at a local directory; any curl-readable URL works).
set -euo pipefail

version="${1:?cli version required}"
dest="${2:?install dir required}"
base="${BREAKWATER_CLI_DOWNLOAD_BASE:-https://github.com/stympy/breakwater-cli/releases/download/${version}}"

case "$version" in
  v[0-9]*) ;;
  *) echo "cli-version must be a release tag like v0.3.0, got '$version'" >&2; exit 1 ;;
esac
bare="${version#v}"

case "$(uname -s)" in
  Linux) os=linux ;;
  Darwin) os=darwin ;;
  *) echo "Unsupported runner OS $(uname -s): the action supports Linux and macOS" >&2; exit 1 ;;
esac
case "$(uname -m)" in
  x86_64|amd64) arch=amd64 ;;
  arm64|aarch64) arch=arm64 ;;
  *) echo "Unsupported architecture $(uname -m)" >&2; exit 1 ;;
esac

archive="breakwater_${bare}_${os}_${arch}.tar.gz"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

echo "Downloading ${archive} from ${base}" >&2
curl --fail --silent --show-error --location --retry 3 -o "$work/$archive" "$base/$archive" >&2 \
  || { echo "Could not download $archive. Is $version a published breakwater-cli release?" >&2; exit 1; }
curl --fail --silent --show-error --location --retry 3 -o "$work/checksums.txt" "$base/checksums.txt" >&2 \
  || { echo "Could not download checksums.txt for $version" >&2; exit 1; }

expected="$(awk -v f="$archive" '$2 == f || $2 == "*" f { print $1; exit }' "$work/checksums.txt")"
if [ -z "$expected" ]; then
  echo "checksums.txt has no entry for $archive" >&2
  exit 1
fi
if command -v sha256sum >/dev/null 2>&1; then
  actual="$(sha256sum "$work/$archive" | awk '{print $1}')"
else
  actual="$(shasum -a 256 "$work/$archive" | awk '{print $1}')"
fi
if [ "$expected" != "$actual" ]; then
  echo "Checksum mismatch for $archive: expected $expected, got $actual" >&2
  exit 1
fi
echo "Checksum OK ($actual)" >&2

mkdir -p "$dest"
tar -xzf "$work/$archive" -C "$dest" breakwater
chmod +x "$dest/breakwater"
echo "$dest"
