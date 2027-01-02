#!/usr/bin/env bash
# Build the Flatpak from flatpak/ into a single-file bundle: build-flatpak.sh [OUT.flatpak]
# Needs flatpak, flatpak-builder and network (runtime, SDK and sources; the build itself has none).
# Installs the SDK into the user's flatpak installation.
set -euo pipefail
cd "$(dirname "$0")/.."

id=io.github.jvitkauskas.m-flasher
out=${1:-m-flasher-x86_64.flatpak}
flathub=https://dl.flathub.org/repo/flathub.flatpakrepo
work=.flatpak-builder

flatpak remote-add --user --if-not-exists flathub "$flathub"
# rofiles-fuse only protects the build cache, and needs a working setuid fusermount.
flatpak-builder --disable-rofiles-fuse --user --install-deps-from=flathub --arch=x86_64 --force-clean \
  --state-dir="$work" --repo="$work/repo" "$work/build" "flatpak/$id.yml"
# --runtime-repo: lets flatpak find the runtime where Flathub is not set up yet.
flatpak build-bundle --arch=x86_64 --runtime-repo="$flathub" "$work/repo" "$out" "$id" stable
echo "$out"
