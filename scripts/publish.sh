#!/usr/bin/env bash
# Runs `breakwater vendor releases create` from the action's inputs, which
# arrive as INPUT_* environment variables, and writes the action outputs.
# Env: INPUT_TOKEN (passed on as BREAKWATER_API_TOKEN), INPUT_PRODUCT_ID,
#      INPUT_VERSION, INPUT_NOTES, INPUT_NOTES_FILE, INPUT_IMAGES,
#      INPUT_EXTERNAL_IMAGES, INPUT_FILES, INPUT_HOST, GITHUB_OUTPUT.
#      BREAKWATER_BIN overrides the binary (default: breakwater on PATH).
set -euo pipefail

bin="${BREAKWATER_BIN:-breakwater}"
: "${INPUT_TOKEN:?token is required}"
: "${INPUT_PRODUCT_ID:?product-id is required}"
: "${INPUT_VERSION:?version is required}"
command -v jq >/dev/null || { echo "jq is required (it is preinstalled on GitHub-hosted runners)" >&2; exit 1; }

if [ -n "${INPUT_NOTES:-}" ] && [ -n "${INPUT_NOTES_FILE:-}" ]; then
  echo "Give notes or notes-file, not both" >&2
  exit 1
fi

# Keep the token out of the command line (process lists); the CLI reads it
# from the environment.
export BREAKWATER_API_TOKEN="$INPUT_TOKEN"
echo "::add-mask::$INPUT_TOKEN"

args=(vendor releases create "$INPUT_PRODUCT_ID" "$INPUT_VERSION" --json)
[ -n "${INPUT_NOTES:-}" ] && args+=(--notes "$INPUT_NOTES")
[ -n "${INPUT_NOTES_FILE:-}" ] && args+=(--notes-file "$INPUT_NOTES_FILE")
[ -n "${INPUT_HOST:-}" ] && args+=(--host "$INPUT_HOST")

# Multi-line lists: one entry per line; blank lines and surrounding
# whitespace are ignored.
add_list() {
  local flag="$1" list="$2" line
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [ -n "$line" ] && args+=("$flag" "$line")
  done <<<"$list"
  return 0
}
add_list --image "${INPUT_IMAGES:-}"
add_list --external-image "${INPUT_EXTERNAL_IMAGES:-}"
add_list --file "${INPUT_FILES:-}"

# stdout is JSON only (the CLI prints nothing else there); errors go to stderr.
out="$("$bin" "${args[@]}")"
published="$(jq -r '.version' <<<"$out")"
url="$(jq -r '.url' <<<"$out")"
echo "Published $published: $url"
{
  echo "version=$published"
  echo "url=$url"
} >>"${GITHUB_OUTPUT:-/dev/null}"
