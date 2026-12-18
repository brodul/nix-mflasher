# M-Flasher (https://github.com/jvitkauskas/m-flasher): firmware backup/restore/flash
# for the M-VAVE FM-1 and SMK-37 Pro/Elite. MIT-licensed upstream (the bundled bootloader/loader files are MIT too, see data/NOTICE.md), not in nixpkgs, so this
# patches the upstream release tarball (links only libc/libgcc; the GUI libraries are dlopen'ed).
# To update: bump version, take the sha256 digest of the linux-x86_64 asset from
# the GitHub release API, convert to SRI.
#
# Also ships the upstream udev rule (uaccess for the unit in JieLi download mode),
# so list the package in services.udev.packages. The CLI/GUI talks SCSI generic:
# boot.kernelModules needs "sg".
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  dbus,
  libGL,
  libxkbcommon,
  wayland,
  libx11,
  libxcursor,
  libxi,
  libxrender,
  libxcb,
}:
stdenv.mkDerivation rec {
  pname = "m-flasher";
  # renovate: datasource=github-releases depName=jvitkauskas/m-flasher
  version = "0.12.1";

  src = fetchurl {
    url = "https://github.com/jvitkauskas/m-flasher/releases/download/v${version}/m-flasher-${version}-linux-x86_64.tar.gz";
    hash = "sha256-wM8AnedEJEwHKvQ58phRjf7VThnNsp2zOm0A+CglMTY=";
  };

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];

  # The window (winit + EGL) dlopens these at run time, so they are not DT_NEEDED
  # and autoPatchelf only finds them through runtimeDependencies.
  runtimeDependencies = [
    dbus
    libGL
    libxkbcommon
    wayland
    libx11
    libxcursor
    libxi
    libxrender
    libxcb
  ];

  sourceRoot = "m-flasher";

  installPhase = ''
    runHook preInstall
    install -Dm755 m-flasher $out/bin/m-flasher
    install -Dm444 LICENSE $out/share/licenses/m-flasher/LICENSE
    install -Dm444 70-m-flasher.rules $out/lib/udev/rules.d/70-m-flasher.rules
    install -Dm444 m-flasher.png $out/share/icons/hicolor/256x256/apps/m-flasher.png
    install -Dm444 /dev/stdin $out/share/applications/m-flasher.desktop <<DESKTOP
    [Desktop Entry]
    Type=Application
    Name=M-Flasher
    Comment=Back up, restore and flash M-VAVE FM-1 / SMK-37 firmware
    Exec=$out/bin/m-flasher
    Icon=m-flasher
    Categories=Utility;
    DESKTOP
    runHook postInstall
  '';

  meta = {
    description = "Firmware flasher for the M-VAVE FM-1 and SMK-37 Pro/Elite";
    homepage = "https://github.com/jvitkauskas/m-flasher";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "m-flasher";
  };
}
