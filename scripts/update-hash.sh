#!/usr/bin/env bash
# Rewrite `hash` in package.nix for the `version` that is in it (after Renovate bumped it).
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(sed -nE 's/^  version = "([^"]+)";/\1/p' package.nix)
url="https://github.com/jvitkauskas/m-flasher/releases/download/v${version}/m-flasher-${version}-linux-x86_64.tar.gz"
hash=$(nix store prefetch-file --json --hash-type sha256 "$url" | jq -r .hash)

sed -i -E "s|^(    hash = )\"[^\"]*\";|\1\"${hash}\";|" package.nix
echo "m-flasher ${version}: ${hash}"
