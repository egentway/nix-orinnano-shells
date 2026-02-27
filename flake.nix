{
  nixConfig = {
    extra-substituters = [ 
        "https://cache.nixos.org"
        "https://cache.nixos-cuda.org"
         ];
    extra-trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
         ];
  };

  inputs = {
    jetpack-nixos.url = "github:anduril/jetpack-nixos";
    nixpkgs.follows = "jetpack-nixos/nixpkgs";
  };

  outputs = { self, nixpkgs, jetpack-nixos }:
    let
      system = "aarch64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config = {
          allowUnfree = true;
          cudaSupport = true;
          cudaCapabilities = [ "8.7" ];
          # This is usually needed because some nvidia-jetpack 
          # dependencies are marked as 'badPlatforms' for aarch64
          # even though they work on Jetson.
         #   allowUnsupportedSystem = true; 
        };
        overlays = [
          jetpack-nixos.overlays.default
          (final: _: { 
            cudaPackages = final.nvidia-jetpack6.cudaPackages; 
          })
        ];
      };

      llama-jetson = pkgs.llama-cpp.override {
        cudaSupport = true;
        cudaPackages = pkgs.nvidia-jetpack6.cudaPackages;
      };

      pytorch-jetson = pkgs.pytorch.override {
        cudaSupport = true;
        cudaPackages = pkgs.nvidia-jetpack6.cudaPackages;
      };
      
    in {
      devShells.${system}.default = pkgs.mkShell {
        buildInputs = [ llama-jetson pytorch-jetson ];

        shellHook = ''
          export LD_LIBRARY_PATH=$LD_LIBRARY_PATH:/usr/lib/aarch64-linux-gnu/tegra
          echo "JetPack 6 (Orin 8.7) Shell Ready."
          echo "To purge memory caches, run: mempurge"
          echo "It might be necessary to avoid allocation failures."
          alias mempurge='sudo sync && echo 3 | sudo tee /proc/sys/vm/drop_caches'
          alias llama-default='llama-server --model ~/models/Llama-3.2-3B-Instruct-Q4_K_S.gguf --host 0.0.0.0 --port 8080 --n-gpu-layers -1 --ctx-size 4096'
          echo "llama-cli --version"
          eval "llama-cli --version"
          echo "python -c 'import torch; print(torch.cuda.is_available())'"
          eval "python -c 'import torch; print(torch.cuda.is_available())'"
        '';
      };
    };
}