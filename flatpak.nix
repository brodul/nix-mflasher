# Single-file Flatpak bundle of the Nix-built m-flasher, without flatpak-builder: the binary is
# retargeted from the Nix store to the org.freedesktop runtime, which has all libraries it links
# or dlopens. Nothing is downloaded: the runtime is only named in the metadata.
{
  lib,
  runCommand,
  appstream,
  flatpak,
  ostree,
  patchelf,
  removeReferencesTo,
  m-flasher,
  # Seconds since the epoch, for the bundle and its release entry.
  timestamp,
}:
let
  # Upstream's ID for its desktop file, metainfo and window.
  id = "io.github.jvitkauskas.m-flasher";
  branch = "stable";
  runtimeVersion = "26.08";
  # glibc of that runtime. The `flatpak-runtime` flake check compares the binary with it:
  # once nixpkgs' glibc gets ahead and the binary uses it, move to a newer runtime.
  runtimeGlibc = "2.44";

  finishArgs = [
    "--socket=wayland"
    "--socket=fallback-x11"
    # The unit in download mode is a SCSI generic node (/dev/sgN), and flatpak has no narrower
    # permission for those. Also covers the GPU and /dev/snd (download mode over USB MIDI).
    "--device=all"
    # Automatic backups, made before every write, go to $HOME/Documents/M-Flasher: the literal
    # path, so not xdg-documents. Without this they would vanish with the sandbox. Other files
    # are opened through the file chooser portal.
    "--filesystem=~/Documents/M-Flasher:create"
  ];

  # The app directory as `flatpak build-init` and `build-finish` would leave it.
  app =
    runCommand "m-flasher-flatpak-app-${m-flasher.version}"
      {
        nativeBuildInputs = [
          appstream
          flatpak
          patchelf
          removeReferencesTo
        ];
        # /nix/store does not exist in the Flatpak: fail the build on any reference to it.
        allowedReferences = [ ];
      }
      ''
        export HOME=$TMPDIR
        src=${m-flasher.src}
        share=$out/files/share

        install -Dm755 ${lib.getExe m-flasher} $out/files/bin/m-flasher
        bin=$out/files/bin/m-flasher
        # patchelf leaves the old strings behind as dead bytes: scrub those paths, and only
        # those, so that allowedReferences still catches any other.
        oldPaths=$(patchelf --print-rpath $bin | tr : '\n'; patchelf --print-interpreter $bin)
        patchelf --set-interpreter /lib64/ld-linux-x86-64.so.2 --remove-rpath $bin
        for path in $oldPaths; do
          remove-references-to -t "$(cut -d/ -f1-4 <<<"$path")" $bin
        done

        install -Dm644 $src/linux/m-flasher.png $share/icons/hicolor/256x256/apps/${id}.png
        install -Dm644 $src/linux/package/${id}.desktop -t $share/applications
        install -Dm644 $src/linux/package/${id}.metainfo.xml -t $share/metainfo
        # Upstream's own packages add the release at build time too; flatpak shows it as the version,
        # but only if it has a date.
        substituteInPlace $share/metainfo/${id}.metainfo.xml --replace-fail '</component>' \
          '<releases><release version="${m-flasher.version}" timestamp="${toString timestamp}"/></releases></component>'
        install -Dm644 $src/LICENSE -t $share/licenses/${id}
        # Not active from in here: for the user to copy to the host (see README.md).
        install -Dm644 $src/linux/70-m-flasher.rules -t $share/m-flasher

        # The catalog that software centers read from the bundle.
        appstreamcli compose --prefix=/ --origin=${id} --result-root=$out/files \
          --data-dir=$share/app-info/xmls --icons-dir=$share/app-info/icons/flatpak \
          --components=${id} $out/files

        mkdir -p $out/var/tmp
        cat > $out/metadata <<METADATA
        [Application]
        name=${id}
        runtime=org.freedesktop.Platform/x86_64/${runtimeVersion}
        sdk=org.freedesktop.Sdk/x86_64/${runtimeVersion}
        METADATA
        flatpak build-finish $out --command=m-flasher ${lib.escapeShellArgs finishArgs}
      '';
in
runCommand "m-flasher-flatpak-${m-flasher.version}"
  {
    nativeBuildInputs = [
      flatpak
      ostree
    ];
    passthru = { inherit app runtimeGlibc; };
    meta = {
      description = "${m-flasher.meta.description} (Flatpak bundle)";
      inherit (m-flasher.meta) homepage license platforms;
    };
  }
  ''
    export HOME=$TMPDIR
    # --disable-sandbox is about flatpak's icon validator: no bubblewrap inside the Nix sandbox.
    flatpak build-export --arch=x86_64 --disable-sandbox --timestamp="$(date -u -d @${toString timestamp} +%FT%TZ)" \
      --subject="M-Flasher ${m-flasher.version}" repo ${app} ${branch}
    mkdir $out
    # --runtime-repo: lets flatpak find the runtime where Flathub is not set up yet.
    flatpak build-bundle --arch=x86_64 \
      --runtime-repo=https://dl.flathub.org/repo/flathub.flatpakrepo \
      repo $out/m-flasher-x86_64.flatpak ${id} ${branch}
  ''
