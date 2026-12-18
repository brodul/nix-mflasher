self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.m-flasher;
  package = self.packages.${pkgs.stdenv.hostPlatform.system}.m-flasher;
in
{
  options.programs.m-flasher = {
    enable = lib.mkEnableOption "M-Flasher, the M-VAVE FM-1 / SMK-37 firmware tool";
    package = lib.mkOption {
      type = lib.types.package;
      default = package;
      description = "The m-flasher package (unfree: needs nixpkgs.config.allowUnfree).";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    # uaccess for the unit in download mode, so it runs without root.
    services.udev.packages = [ cfg.package ];
    # M-Flasher talks SCSI generic.
    boot.kernelModules = [ "sg" ];
  };
}
