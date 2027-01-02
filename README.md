# nix-mflasher

Nix package, NixOS module and Flatpak for [M-Flasher](https://github.com/jvitkauskas/m-flasher),
the firmware backup/restore/flash tool for the M-VAVE FM-1 and SMK-37 Pro/Elite.

M-Flasher (MIT) is not in nixpkgs. This repo builds it from source with `rustPlatform`
(upstream tests run in the build). The GUI libraries are `dlopen`ed, so they are added to the RPATH by hand.

## Use

Try it:

```
nix run github:brodul/nix-mflasher
```

NixOS (installs the package, its udev rule so you do not need root, and the `sg` kernel module):

```nix
{
  inputs.nix-mflasher.url = "github:brodul/nix-mflasher";
  # ...
  modules = [
    nix-mflasher.nixosModules.default
    { programs.m-flasher.enable = true; }
  ];
}
```

Then replug the unit, put it in download mode (hold REC while switching on, or
`m-flasher download-mode`) and start with "Back up the whole flash".

## Flatpak

For x86_64 Linux without Nix. Download `m-flasher-x86_64.flatpak` from the
[latest release](https://github.com/brodul/nix-mflasher/releases/latest), then:

```
flatpak install --user ./m-flasher-x86_64.flatpak
flatpak run io.github.jvitkauskas.m-flasher            # the window
flatpak run io.github.jvitkauskas.m-flasher --help     # the command line
```

It needs the `org.freedesktop.Platform` runtime from [Flathub](https://flathub.org/setup).
A bundle does not update itself: install the one from a newer release over it.

A Flatpak cannot set up the host. Let your user reach the unit (the udev rule is in the
Flatpak) and load the SCSI generic driver, now and at every boot:

```
flatpak run --command=cat io.github.jvitkauskas.m-flasher /app/share/m-flasher/70-m-flasher.rules |
  sudo tee /etc/udev/rules.d/70-m-flasher.rules
sudo udevadm control --reload
echo sg | sudo tee /etc/modules-load.d/m-flasher.conf
sudo modprobe sg
```

Then replug the unit. (On NixOS use the module above, which does both.)

Permissions: the display, `~/Documents/M-Flasher` (automatic backups go to `backups` in there)
and all devices, because Flatpak has nothing narrower for `/dev/sg*`. No network, no other files:
keep backups and firmware packages for the command line in `~/Documents/M-Flasher`. In the window,
"Save full backup" belongs there too: it writes a `.json` next to the `.bin`, and elsewhere the
sandbox only gets access to the one file you picked.

Build it yourself with `scripts/build-flatpak.sh` (needs `flatpak` and `flatpak-builder`; on NixOS
`nix shell nixpkgs#flatpak-builder nixpkgs#appstream nixpkgs#git -c scripts/build-flatpak.sh`).

## CI

`.github/workflows/ci.yml` runs on every push to `main`, every PR and weekly. `nix flake check`:

- `package`: builds and runs `m-flasher --help`.
- `gui-libraries`: the Wayland/X11/GL/xkbcommon/dbus libraries are in the RPATH (without them the window fails with "The wayland library could not be loaded").
- `module`: the NixOS module evaluates, ships the udev rule and loads `sg`.
- `cli`: with no unit attached the CLI refuses cleanly (usage error, `SG_IO failed`) instead of crashing.
- `flatpak-sources`: `flatpak/sources.json` matches the version in `package.nix`.

`flatpak.yml` builds the Flatpak bundle, then installs it on a fresh `ubuntu-latest` runner and runs
`m-flasher --help`.

Talking to a real unit is not tested in CI.

## Upstream updates and releases

- `renovate.yml` (daily) runs Renovate, which opens a PR bumping `version` in `package.nix` when
  jvitkauskas/m-flasher publishes a release. The same workflow then refreshes the
  hashes and the Flatpak sources (`scripts/update-hash.sh`), runs the flake checks and the Flatpak test
  on that commit, merges it and calls `release.yml`.
  Set a `RENOVATE_TOKEN` secret (fine-grained PAT) if you want CI to run on the PR as well.
- `release.yml` tags and publishes a GitHub release `vX.Y.Z` for the packaged upstream version
  if it has none yet, and attaches the Flatpak bundle if it is missing. Pin a version with `github:brodul/nix-mflasher/v0.12.1`.

## Manual update

Bump `version` in `package.nix`, run `scripts/update-hash.sh` (source hash, `cargoHash` and `flatpak/sources.json`).
