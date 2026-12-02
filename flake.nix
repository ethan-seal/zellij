{
  # Fork-only: upstream zellij has no Nix packaging. This builds the fork through
  # nixpkgs' own zellij-unwrapped, swapping in this tree's source and Cargo.lock.
  description = "zellij, built from the ethan-seal fork";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ];
    in
    {
      # Replaces zellij-unwrapped, so nixpkgs' zellij wrapper and anything else
      # that takes zellij from pkgs gets the fork.
      overlays.default = _final: prev: {
        zellij-unwrapped = prev.zellij-unwrapped.overrideAttrs (old: {
          src = self;
          version = (builtins.fromTOML (builtins.readFile ./Cargo.toml)).workspace.package.version;
          cargoDeps = prev.rustPlatform.importCargoLock { lockFile = ./Cargo.lock; };
          # The lock pulls in aws-lc-sys, which nixpkgs' cargo hook forces onto the system library.
          buildInputs = old.buildInputs ++ [ prev.aws-lc ];
        });
      };

      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ self.overlays.default ];
          };
        in
        {
          # nixpkgs runs the workspace's cargo tests in its checkPhase.
          inherit (pkgs) zellij-unwrapped zellij;
          default = pkgs.zellij;
        });
    };
}
