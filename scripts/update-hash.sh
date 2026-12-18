#!/usr/bin/env bash
# Rewrite `hash` (source) and `cargoHash` in package.nix for the `version` that is in it
# (after Renovate bumped it). Needs nix and network.
set -euo pipefail
cd "$(dirname "$0")/.."

fake="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
version=$(sed -nE 's/^  version = "([^"]+)";/\1/p' package.nix)

set_hash() { sed -i -E "s|^(    hash = )\"[^\"]*\";|\1\"$1\";|" package.nix; }
set_cargo() { sed -i -E "s|^(  cargoHash = )\"[^\"]*\";|\1\"$1\";|" package.nix; }

src=$(nix flake prefetch --json "github:jvitkauskas/m-flasher/v${version}" | jq -r .hash)
set_hash "$src"

# cargoHash: build with a fake one and read the real one from the mismatch error.
set_cargo "$fake"
got=$(nix build .#default --no-link 2>&1 | sed -nE 's/^ *got: *(sha256-[A-Za-z0-9+\/=]+)$/\1/p' | head -1 || true)
[ -n "$got" ] || { echo "could not determine cargoHash" >&2; exit 1; }
set_cargo "$got"
echo "m-flasher ${version}: src ${src}, cargo ${got}"
