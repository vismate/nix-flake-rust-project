{
  description = "Rust Project";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      rust-overlay,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      perSystem = nixpkgs.lib.genAttrs systems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ rust-overlay.overlays.default ];
          };

          lib = pkgs.lib;

          toolchainManifest = lib.importTOML ./rust-toolchain.toml;
          rustToolchain = pkgs.rust-bin.fromRustupToolchainFile ./rust-toolchain.toml;

          rustPlatform = pkgs.makeRustPlatform {
            cargo = rustToolchain;
            rustc = rustToolchain;
          };

          manifest = (lib.importTOML ./Cargo.toml).package;
          pname = manifest.name;
          version = manifest.version;

          # Add build tools (pkg-config, cmake, ...) and libraries here as needed.
          nativeBuildInputs = [ ];
          buildInputs = [ ];

          # Optional tools available only in the development shell.
          devTools = [ ];

          package = rustPlatform.buildRustPackage {
            inherit
              pname
              version
              nativeBuildInputs
              buildInputs;

            src = lib.fileset.toSource {
              root = ./.;
              fileset = lib.fileset.unions [
                ./Cargo.toml
                ./Cargo.lock
                ./src
              ];
            };

            cargoLock.lockFile = ./Cargo.lock;

            doCheck = true;

            meta = {
              mainProgram = pname;
            }
            // lib.optionalAttrs (manifest ? description) {
              description = manifest.description;
            }
            // lib.optionalAttrs (manifest ? license) {
              license = lib.getLicenseFromSpdxIdOr manifest.license manifest.license;
            }
            // lib.optionalAttrs ((manifest ? homepage) || (manifest ? repository)) {
              homepage = manifest.homepage or manifest.repository;
            };
          };

          devShell = pkgs.mkShell (
            {
              packages = [ rustToolchain ] ++ nativeBuildInputs ++ devTools;
              inherit buildInputs;

              RUST_BACKTRACE = "1";

              shellHook = lib.optionalString (buildInputs != [ ]) ''
                export LD_LIBRARY_PATH="${lib.makeLibraryPath buildInputs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
              '';
            }
            // lib.optionalAttrs (lib.elem "rust-src" (toolchainManifest.toolchain.components or [ ])) {
              RUST_SRC_PATH = "${rustToolchain}/lib/rustlib/src/rust/library";
            }
          );
        in
        {
          packages.default = package;
          checks.default = package;
          devShells.default = devShell;
        }
      );
    in
    {
      packages = nixpkgs.lib.mapAttrs (_: outputs: outputs.packages) perSystem;
      checks = nixpkgs.lib.mapAttrs (_: outputs: outputs.checks) perSystem;
      devShells = nixpkgs.lib.mapAttrs (_: outputs: outputs.devShells) perSystem;
    };
}
