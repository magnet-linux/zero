let
  nixpkgs = builtins.fetchTarball {
    name = "nixpkgs-bootstrap-26.05";
    url = "https://releases.nixos.org/nixos/26.05/nixos-26.05.11985.26f4107e47e3/nixexprs.tar.xz";
    sha256 = "1kq5sh4s7issnq7l6923dbiv1aqsqnz5jvgilj6x0idlk6kipfsx";
  };
in import nixpkgs { system = "x86_64-linux"; }
