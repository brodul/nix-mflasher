#!/usr/bin/env bash
# Install a bundle for the current user and check that it starts: test-flatpak.sh BUNDLE
# Needs flatpak and network (the runtime). Leaves the app installed.
set -euo pipefail

id=io.github.jvitkauskas.m-flasher
root=$(cd "$(dirname "$0")/.." && pwd)
version=$(sed -nE 's/^  version = "([^"]+)";/\1/p' "$root/package.nix")

flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user --noninteractive --reinstall "$1"

help=$(flatpak run --user "$id" --help)
echo "$help"
grep -q '^usage: m-flasher' <<<"$help"

installed=$(flatpak info --user "$id" | sed -nE 's/^ *Version: *//p')
[ "$installed" = "$version" ] || { echo "bundle is version '$installed', package.nix has '$version'" >&2; exit 1; }
