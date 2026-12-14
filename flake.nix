{
  description = "Managed materialization of Nix-built files";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/3181085bfd08663b6b9e60bc7a8395c2aaa741bd";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zig = {
      url = "github:silversquirl/zig-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs = {
    self,
    nixpkgs,
    treefmt-nix,
    zig,
    ...
  }: let
    systems = [
      "aarch64-darwin"
      "aarch64-linux"
      "x86_64-linux"
    ];
    zigFor = system: zig.packages.${system}.zig_0_17_1;
    treefmtFor = system:
      import ./treefmt.nix {
        pkgs = nixpkgs.legacyPackages.${system};
        inherit treefmt-nix;
        zig = zigFor system;
      };
  in {
    lib = import ./nix/lib.nix {
      inherit self;
      inherit (nixpkgs) lib;
    };
    formatter = nixpkgs.lib.genAttrs systems (system: (treefmtFor system).config.build.wrapper);
    checks = nixpkgs.lib.genAttrs systems (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      formatting = (treefmtFor system).config.build.check self;
      integration = import ./nix/integration-check.nix {
        inherit pkgs;
        impryntLib = self.lib;
        package = self.packages.${system}.imprynt;
      };
      engine =
        pkgs.runCommand "imprynt-engine-tests" {
          nativeBuildInputs = [
            (zigFor system)
          ];
        } ''
          cp -R ${./.} source
          chmod -R u+w source
          cd source
          export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-global"
          export ZIG_LOCAL_CACHE_DIR="$TMPDIR/zig-local"
          zig build test --summary all
          touch "$out"
        '';
    });
    packages = nixpkgs.lib.genAttrs systems (system: let
      pkgs = nixpkgs.legacyPackages.${system};
      imprynt = pkgs.callPackage ./nix/package.nix {zig = zigFor system;};
    in {
      inherit imprynt;
      default = imprynt;
      zig = zigFor system;
    });
    apps = nixpkgs.lib.genAttrs systems (system: {
      default = {
        type = "app";
        program = "${self.packages.${system}.imprynt}/bin/imprynt";
        inherit (self.packages.${system}.imprynt) meta;
      };
    });
    devShells = nixpkgs.lib.genAttrs systems (system: let
      pkgs = nixpkgs.legacyPackages.${system};
      zigPkg = zigFor system;
    in {
      default = pkgs.mkShellNoCC {
        packages = [
          zigPkg
          zigPkg.zls
          pkgs.lldb
          (treefmtFor system).config.build.wrapper
        ];
      };
    });
  };
}
