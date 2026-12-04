let
  pkgs = import ../nixpkgs.nix;
  inherit (pkgs) lib;

  repo = import ../x86-sources.nix { inherit lib; };
  sources = map (line:
    let row = lib.splitString "  " line;
    in pkgs.fetchurl { url = builtins.elemAt row 1; sha256 = builtins.head row; }
  ) (lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile ../../../bootstrap/sources.lock)));
in pkgs.runCommand "zero-bootstrap-x86_64-linux" {} ''
  set -eu -o pipefail
  mkdir "$TMPDIR/sources"
  for archive in ${lib.escapeShellArgs (map toString sources)}; do
    tar -C "$TMPDIR/sources" -xf "$archive"
  done
  cd ${repo}
  zero/zero bootstrap/bootstrap.zero "$TMPDIR/sources" "$TMPDIR/root" "$NIX_BUILD_CORES" gcc
  cmp "$TMPDIR/root/usr/bin/zero" zero/zero-x86_64
  install -Dm644 ${../../../LICENSE} "$TMPDIR/root/usr/share/licenses/zero/LICENSE"
  mkdir "$out"
  tar -C "$TMPDIR/root" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf - . |
    gzip -n > "$out/zero-gcc-musl-x86_64-linux.tar.gz"
''
