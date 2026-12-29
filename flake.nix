{

  description = "bloodhound - Blazing-fast Linux junk cleaner, disk monitor, and filesystem mapper TUI";

  inputs = {

    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems =
        f:
        nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            pkgs = import nixpkgs { inherit system; };
          }
        );
    in

    {
      packages = forAllSystems (
        { pkgs }:
        let
          bloodhound = pkgs.callPackage ./package.nix { };
        in
        {
          inherit bloodhound;

          default = bloodhound;

        }
      );

      apps = forAllSystems (
        { pkgs }:
        let
          pkg = self.packages.${pkgs.stdenv.hostPlatform.system}.bloodhound;
        in
        {
          default = {
            type = "app";
            program = "${pkg}/bin/bloodhound";
            meta = pkg.meta;
          };
        }
      );

      devShells = forAllSystems (
        { pkgs }:
        {
          default = pkgs.mkShell {
            inputsFrom = [ self.packages.${pkgs.stdenv.hostPlatform.system}.bloodhound ];
          };
        }
      );
      overlays.default = final: _prev: {
        bloodhound = final.callPackage ./package.nix { };
      };
    };
}
