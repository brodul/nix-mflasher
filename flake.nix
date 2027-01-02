{
  description = "Nix package and NixOS module for M-Flasher (M-VAVE FM-1 / SMK-37 firmware tool)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      packages.${system} = rec {
        m-flasher = pkgs.callPackage ./package.nix { };
        default = m-flasher;
      };

      overlays.default = final: _prev: { m-flasher = final.callPackage ./package.nix { }; };

      # Adds the package, its udev rule and the sg kernel module.
      nixosModules.default = import ./module.nix self;

      checks.${system} = {
        # Builds, and the binary starts (autoPatchelf found libc/libgcc).
        package = self.packages.${system}.m-flasher.overrideAttrs (old: {
          doInstallCheck = true;
          installCheckPhase = ''
            $out/bin/m-flasher --help | grep -q '^usage: m-flasher'
          '';
        });

        # No unit attached: the CLI must refuse cleanly (exit 1 + a message), not crash.
        cli = pkgs.runCommand "m-flasher-cli" { } ''
          m=${self.packages.${system}.m-flasher}/bin/m-flasher
          res=$($m bogus 2>&1) && { echo "bogus command succeeded"; exit 1; }
          echo "$res" | grep -q '^Refused: usage: m-flasher' || { echo "$res"; exit 1; }
          res=$($m info --device /dev/null 2>&1) && { echo "info on /dev/null succeeded"; exit 1; }
          echo "$res" | grep -q 'SG_IO failed' || { echo "$res"; exit 1; }
          touch $out
        '';

        # The GUI libraries are dlopen'ed, so they are not DT_NEEDED: they must be in the RPATH.
        gui-libraries =
          pkgs.runCommand "m-flasher-gui-libraries" { nativeBuildInputs = [ pkgs.patchelf ]; }
            ''
              rpath=$(patchelf --print-rpath ${self.packages.${system}.m-flasher}/bin/m-flasher)
              for lib in wayland libxkbcommon libx11 libglvnd dbus; do
                echo "$rpath" | tr ':' '\n' | grep -q "$lib" || { echo "missing $lib in RPATH: $rpath"; exit 1; }
              done
              touch $out
            '';

        # flatpak/sources.json is what sources.nix generates for the version in package.nix.
        # The commit and its date are not derivable from `src`; flatpak-builder checks that
        # the commit is the tag's.
        flatpak-sources =
          let
            inherit (self.packages.${system}.m-flasher) src version;
            committed = builtins.fromJSON (builtins.readFile ./flatpak/sources.json);
            timestamp = builtins.match ".* timestamp=\"([0-9]+)\".*" (builtins.elemAt committed 1).contents;
            expected = import ./flatpak/sources.nix {
              inherit version;
              rev = (builtins.head committed).commit;
              timestamp = builtins.head timestamp;
              cargoLock = builtins.readFile "${src}/Cargo.lock";
            };
          in
          pkgs.runCommand "m-flasher-flatpak-sources" { } (
            if committed == expected then
              "touch $out"
            else
              ''
                echo "flatpak/sources.json does not match package.nix ${version}: run scripts/update-hash.sh"
                exit 1
              ''
          );

        # The module evaluates and wires the udev rule and the sg module.
        module =
          let
            cfg =
              (nixpkgs.lib.nixosSystem {
                inherit system;
                modules = [
                  self.nixosModules.default
                  {
                    boot.loader.grub.enable = false;
                    fileSystems."/" = {
                      device = "none";
                      fsType = "tmpfs";
                    };
                    programs.m-flasher.enable = true;
                    system.stateVersion = "25.11";
                  }
                ];
              }).config;
          in
          assert builtins.elem "sg" cfg.boot.kernelModules;
          pkgs.runCommand "m-flasher-module" { } ''
            test -e ${builtins.head cfg.services.udev.packages}/lib/udev/rules.d/70-m-flasher.rules
            touch $out
          '';
      };

      formatter.${system} = pkgs.nixfmt;
    };
}
