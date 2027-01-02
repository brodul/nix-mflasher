#!/usr/bin/env bash
# Make everything follow the `version` in package.nix (after Renovate bumped it): `hash` (source)
# and `cargoHash` there, and the Flatpak's flatpak/sources.json. Needs nix and network.
set -euo pipefail
cd "$(dirname "$0")/.."

fake="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
version=$(sed -nE 's/^  version = "([^"]+)";/\1/p' package.nix)

set_hash() { sed -i -E "s|^(    hash = )\"[^\"]*\";|\1\"$1\";|" package.nix; }
set_cargo() { sed -i -E "s|^(  cargoHash = )\"[^\"]*\";|\1\"$1\";|" package.nix; }

# One fetch for both packages, so they cannot end up on different sources.
fetched=$(nix flake prefetch --json "github:jvitkauskas/m-flasher/v${version}")
src=$(jq -er .hash <<<"$fetched")
rev=$(jq -er .locked.rev <<<"$fetched")
set_hash "$src"

sources=$(
  VERSION=$version REV=$rev TIMESTAMP=$(jq -er .locked.lastModified <<<"$fetched") \
    LOCK=$(jq -er .storePath <<<"$fetched")/Cargo.lock \
    nix eval --json --impure --expr 'import ./flatpak/sources.nix {
      version = builtins.getEnv "VERSION";
      rev = builtins.getEnv "REV";
      timestamp = builtins.fromJSON (builtins.getEnv "TIMESTAMP");
      cargoLock = builtins.readFile (builtins.getEnv "LOCK");
    }'
)
jq . <<<"$sources" > flatpak/sources.json

# cargoHash: build with a fake one and read the real one from the mismatch error.
set_cargo "$fake"
got=$(nix build .#default --no-link 2>&1 | sed -nE 's/^ *got: *(sha256-[A-Za-z0-9+\/=]+)$/\1/p' | head -1 || true)
[ -n "$got" ] || { echo "could not determine cargoHash" >&2; exit 1; }
set_cargo "$got"
echo "m-flasher ${version}: src ${src}, commit ${rev}, cargo ${got}"
