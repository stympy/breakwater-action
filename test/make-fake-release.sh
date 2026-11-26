#!/usr/bin/env bash
# Builds a local stand-in for a breakwater-cli GitHub release in <dir>:
# breakwater_<ver>_<os>_<arch>.tar.gz around the given binary, plus
# checksums.txt in goreleaser's format.
# Usage: make-fake-release.sh <dir> <version tag, e.g. v0.3.0> <binary>
set -euo pipefail
dir="$1" tag="$2" bin="$3"
bare="${tag#v}"
case "$(uname -s)" in Linux) os=linux ;; Darwin) os=darwin ;; esac
case "$(uname -m)" in x86_64|amd64) arch=amd64 ;; arm64|aarch64) arch=arm64 ;; esac
archive="breakwater_${bare}_${os}_${arch}.tar.gz"
mkdir -p "$dir"
stage="$(mktemp -d)"
cp "$bin" "$stage/breakwater"
tar -czf "$dir/$archive" -C "$stage" breakwater
rm -rf "$stage"
if command -v sha256sum >/dev/null; then sum="$(sha256sum "$dir/$archive" | awk '{print $1}')"; else sum="$(shasum -a 256 "$dir/$archive" | awk '{print $1}')"; fi
# Another platform's entry first, like the real file.
echo "0000000000000000000000000000000000000000000000000000000000000000  breakwater_${bare}_windows_amd64.zip" > "$dir/checksums.txt"
echo "$sum  $archive" >> "$dir/checksums.txt"
