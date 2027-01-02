# The flatpak-builder sources of one M-Flasher release: upstream's git tag pinned to its commit,
# the AppStream release entry, and every crate in Cargo.lock as a vendored cargo source, so the
# build needs no network. scripts/update-hash.sh writes the result to sources.json; the
# `flatpak-sources` flake check fails when sources.json no longer matches package.nix.
{
  version,
  rev,
  # Commit date, seconds since the epoch.
  timestamp,
  # Contents of upstream's Cargo.lock.
  cargoLock,
}:
let
  registry = "registry+https://github.com/rust-lang/crates.io-index";
  vendor = "cargo/vendor";

  crates = builtins.filter (p: p ? source) (builtins.fromTOML cargoLock).package;

  crateSources =
    p:
    let
      dest = "${vendor}/${p.name}-${p.version}";
    in
    if p.source != registry then
      throw "flatpak/sources.nix: ${p.name} ${p.version} comes from ${p.source}, only crates.io is supported"
    else
      [
        {
          type = "archive";
          archive-type = "tar-gzip";
          url = "https://static.crates.io/crates/${p.name}/${p.name}-${p.version}.crate";
          sha256 = p.checksum;
          inherit dest;
        }
        {
          type = "inline";
          contents = builtins.toJSON {
            package = p.checksum;
            files = { };
          };
          inherit dest;
          dest-filename = ".cargo-checksum.json";
        }
      ];
in
[
  {
    type = "git";
    url = "https://github.com/jvitkauskas/m-flasher.git";
    tag = "v${version}";
    commit = rev;
  }
  {
    type = "inline";
    contents = ''
      <releases>
        <release version="${version}" timestamp="${toString timestamp}"/>
      </releases>
    '';
    dest-filename = "releases.xml";
  }
]
++ builtins.concatMap crateSources crates
++ [
  {
    type = "inline";
    contents = ''
      [source.crates-io]
      replace-with = "vendored-sources"

      [source.vendored-sources]
      directory = "${vendor}"
    '';
    dest = "cargo";
    dest-filename = "config.toml";
  }
]
