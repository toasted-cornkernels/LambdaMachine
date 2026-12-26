{
  description = "LambdaMachine";
  inputs = {
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";
    nixpkgs-darwin-26-05.url = "github:nixos/nixpkgs/nixpkgs-26.05-darwin";
    # nixpkgs-darwin-26-05.url = "github:nixos/nixpkgs/nixpkgs-26.05-darwin";
    nixpkgs.url = "github:nixos/nixpkgs/release-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs-darwin-26-05";
    };
    nix-darwin-intel = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs-darwin-26-05";
    };
    home-manager-darwin = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs-darwin-26-05";
    };
    home-manager-darwin-intel = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs-darwin-26-05";
    };
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-on-droid = {
      url = "github:nix-community/nix-on-droid/master";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
      nix-darwin,
      nix-darwin-intel,
      home-manager-darwin,
      home-manager-darwin-intel,
      home-manager,
      nix-on-droid,
      ...
    }@inputs:
    {
      darwinConfigurations = {
        iMac27Intel =
          let
            username = "jslee";
          in
          nix-darwin-intel.lib.darwinSystem {
            system = "x86_64-darwin";
            specialArgs = {
              inherit inputs username;
            };
            modules = [
              ./Darwin/iMac27Intel/darwin-configuration.nix
              home-manager-darwin-intel.darwinModules.home-manager
              {
                home-manager.useGlobalPkgs = true;
                home-manager.useUserPackages = true;
                home-manager.users.jslee = import ./Darwin/iMac27Intel/home.nix;
                home-manager.extraSpecialArgs = {
                  inherit inputs username nixpkgs-unstable;
                  lambdaMachineDir = "LambdaMachine";
                };
                home-manager.backupFileExtension = "backup";
                home-manager.sharedModules = [
                  ./Darwin/common-home.nix
                ];
              }
            ];
          };
        MacBook14M1Max =
          let
            username = "jslee";
          in
          nix-darwin.lib.darwinSystem {
            system = "aarch64-darwin";
            specialArgs = {
              inherit inputs username;
            };
            modules = [
              ./Darwin/MacBook14M1Max/darwin-configuration.nix
              home-manager-darwin.darwinModules.home-manager
              {
                home-manager.useGlobalPkgs = true;
                home-manager.useUserPackages = true;
                home-manager.users.jslee = import ./Darwin/MacBook14M1Max/home.nix;
                home-manager.extraSpecialArgs = {
                  inherit inputs username nixpkgs-unstable;
                  lambdaMachineDir = "LambdaMachine";
                };
                home-manager.backupFileExtension = "backup";
                home-manager.sharedModules = [
                  ./Darwin/common-home.nix
                ];
              }
            ];
          };
        WorkMacBook1 =
          let
            username = "jslee";
          in
          nix-darwin.lib.darwinSystem {
            system = "aarch64-darwin";
            specialArgs = {
              inherit inputs username;
            };
            modules = [
              ./Darwin/WorkMacBook1/darwin-configuration.nix
              home-manager-darwin.darwinModules.home-manager
              {
                home-manager.useGlobalPkgs = true;
                home-manager.useUserPackages = true;
                home-manager.users.jslee = import ./Darwin/WorkMacBook1/home.nix;
                home-manager.extraSpecialArgs = {
                  inherit inputs username nixpkgs-unstable;
                  lambdaMachineDir = "LambdaMachine";
                };
                home-manager.backupFileExtension = "backup";
                home-manager.sharedModules = [
                  ./Darwin/common-home.nix
                ];
              }
            ];
          };
        WorkMacBook2 =
          let
            username = "jlee4430";
          in
          nix-darwin.lib.darwinSystem {
            system = "aarch64-darwin";
            specialArgs = {
              inherit inputs username;
            };
            modules = [
              inputs.determinate.darwinModules.default
              ({ ... }: {
                determinateNix = {
                  enable = true;
                  customSettings = {
                    flake-registry = "/etc/nix/flake-registry.json";
                  };
                };
              })
              ./Darwin/WorkMacBook2/darwin-configuration.nix
              home-manager-darwin.darwinModules.home-manager
              {
                home-manager.useGlobalPkgs = true;
                home-manager.useUserPackages = true;
                # Move pre-existing dotfiles aside instead of aborting activation.
                home-manager.users.jlee4430 = import ./Darwin/WorkMacBook2/home.nix;
                home-manager.extraSpecialArgs = {
                  inherit inputs username nixpkgs-unstable;
                  lambdaMachineDir = "LambdaMachine";
                };
                home-manager.backupFileExtension = "backup";
                home-manager.sharedModules = [
                  ./Darwin/common-home.nix
                ];
              }
            ];
          };
      };
      nixOnDroidConfigurations = {
        ZFold6 = nix-on-droid.lib.nixOnDroidConfiguration {
          pkgs = import nixpkgs { system = "aarch64-linux"; };
          modules = [ ./Android/configuration.nix ];
        };
      };
      nixosConfigurations = {
        KaraokePi4 = nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          modules = [ ./NixOS/KaraokePi4/configuration.nix ];
        };
      };
      nixosModules.pikaraoke = ./NixOS/modules/pikaraoke.nix;
      packages = nixpkgs.lib.genAttrs [ "aarch64-linux" "x86_64-linux" "aarch64-darwin" ] (system: {
        pikaraoke =
          let
            pkgs = nixpkgs.legacyPackages.${system};
          in
          pkgs.callPackage ./Common/packages/pikaraoke/package.nix {
            yt-dlp = pkgs.callPackage ./Common/packages/pikaraoke/yt-dlp.nix { };
          };
      });
      homeConfigurations = {
        CheapChromeBook = home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages."x86_64-linux";
          modules = [ ./ChromeOS/home.nix ];
          extraSpecialArgs = {
            inherit inputs;
            lambdaMachineDir = "LambdaMachine";
          };
        };
      };
    };
}
