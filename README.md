# nix-mflasher

Nix package and NixOS module for [M-Flasher](https://github.com/jvitkauskas/m-flasher),
the firmware backup/restore/flash tool for the M-VAVE FM-1 and SMK-37 Pro/Elite.

M-Flasher is closed-source and not in nixpkgs. This repo patches the upstream Linux x86_64
release tarball (`autoPatchelfHook`; the GUI libraries are `dlopen`ed, so they are listed as
`runtimeDependencies`). The package is unfree: set `nixpkgs.config.allowUnfree = true`.

## Use

Try it:

```
NIXPKGS_ALLOW_UNFREE=1 nix run --impure github:brodul/nix-mflasher
```

NixOS (installs the package, its udev rule so you do not need root, and the `sg` kernel module):

```nix
{
  inputs.nix-mflasher.url = "github:brodul/nix-mflasher";
  # ...
  modules = [
    nix-mflasher.nixosModules.default
    { programs.m-flasher.enable = true; nixpkgs.config.allowUnfree = true; }
  ];
}
```

Then replug the unit, put it in download mode (hold REC while switching on, or
`m-flasher download-mode`) and start with "Back up the whole flash".

## CI

`.github/workflows/ci.yml` runs `nix flake check` on every push, PR and weekly:

- `package`: builds and runs `m-flasher --help`.
- `gui-libraries`: the Wayland/X11/GL/xkbcommon/dbus libraries are in the RPATH (without them the window fails with "The wayland library could not be loaded").
- `module`: the NixOS module evaluates, ships the udev rule and loads `sg`.
- `cli`: with no unit attached the CLI refuses cleanly (usage error, `SG_IO failed`) instead of crashing.

Talking to a real unit is not tested in CI.

## Upstream updates and releases

- `renovate.yml` (daily) runs Renovate, which opens a PR bumping `version` in `package.nix` when
  jvitkauskas/m-flasher publishes a release. The same workflow then refreshes the hash
  (`scripts/update-hash.sh`), runs the flake checks on that commit, merges it and calls `release.yml`.
  Set a `RENOVATE_TOKEN` secret (fine-grained PAT) if you want CI to run on the PR as well.
- `release.yml` tags and publishes a GitHub release `vX.Y.Z` for the packaged upstream version
  if it has none yet. Pin a version with `github:brodul/nix-mflasher/v0.12.1`.

## Manual update

Bump `version` in `package.nix`, run `scripts/update-hash.sh`.
