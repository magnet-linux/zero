{ pkgs }:
let
  inherit (pkgs) lib;
  rows = map (lib.splitString "  ") (lib.splitString "\n" (lib.removeSuffix "\n"
    (builtins.readFile ../../../bootstrap/sources.lock)));
  fetch = name: let
    row = lib.findFirst (r: lib.hasSuffix "/${name}" (builtins.elemAt r 1))
      (throw "missing ${name} from bootstrap/sources.lock") rows;
  in pkgs.fetchurl { url = builtins.elemAt row 1; sha256 = builtins.head row; };
  linaro = pkgs.fetchurl {
    urls = [
      "https://launchpadlibrarian.net/140102870/gcc-linaro-4.7-2013.05.tar.bz2"
      "https://launchpad.net/gcc-linaro/4.7/4.7-2013.05/+download/gcc-linaro-4.7-2013.05.tar.bz2"
    ];
    sha256 = "41c0e7e2decf71d5a141e6000fb0790b0dcfaa9b9dccaad02f2d3fb1cf71ec96";
  };
in {
  inherit fetch;
  backport = [ linaro ] ++ map fetch [ "gmp-4.3.2.tar.bz2" "mpfr-2.4.2.tar.bz2" "mpc-0.8.1.tar.gz" ];
}
