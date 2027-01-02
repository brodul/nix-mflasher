# M-Flasher (https://github.com/jvitkauskas/m-flasher, MIT): firmware backup/restore/flash
# for the M-VAVE FM-1 and SMK-37 Pro/Elite, built from source. Not in nixpkgs.
# The bundled bootloader/loader files are MIT too (data/NOTICE.md).
# To update: bump version and run scripts/update-hash.sh (src hash, cargoHash and
# the Flatpak sources).
#
# Also ships the upstream udev rule (uaccess for the unit in JieLi download mode),
# so list the package in services.udev.packages. The CLI/GUI talks SCSI generic:
# boot.kernelModules needs "sg".
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  dbus,
  libGL,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrender,
  pkg-config,
  wayland,
}:
let
  # The window (winit + EGL) dlopens these at run time, so they are not DT_NEEDED
  # and have to be put into the RPATH by hand.
  runtimeLibs = [
    dbus
    libGL
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrender
    wayland
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "m-flasher";
  # renovate: datasource=github-releases depName=jvitkauskas/m-flasher
  version = "0.13.0";

  src = fetchFromGitHub {
    owner = "jvitkauskas";
    repo = "m-flasher";
    tag = "v${finalAttrs.version}";
    hash = "sha256-hXFqh9OKWQ5jd+e9kI7ueGagIZv9VJ+x+OwTM67gv2I=";
  };

  cargoHash = "sha256-1s80ZGietzHDv+NrQdSdYPzg9QWETyeoVwDHcvuLtlk=";

  nativeBuildInputs = [ pkg-config ];

  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath runtimeLibs} $out/bin/m-flasher
  '';

  postInstall = ''
    install -Dm444 LICENSE $out/share/licenses/m-flasher/LICENSE
    install -Dm444 linux/70-m-flasher.rules $out/lib/udev/rules.d/70-m-flasher.rules
    install -Dm444 linux/m-flasher.png $out/share/icons/hicolor/256x256/apps/m-flasher.png
    install -Dm444 /dev/stdin $out/share/applications/m-flasher.desktop <<DESKTOP
    [Desktop Entry]
    Type=Application
    Name=M-Flasher
    Comment=Back up, restore and flash M-VAVE FM-1 / SMK-37 firmware
    Exec=$out/bin/m-flasher
    Icon=m-flasher
    Categories=Utility;
    DESKTOP
  '';

  meta = {
    description = "Firmware flasher for the M-VAVE FM-1 and SMK-37 Pro/Elite";
    homepage = "https://github.com/jvitkauskas/m-flasher";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "m-flasher";
  };
})
