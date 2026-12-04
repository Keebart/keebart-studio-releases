{
  description = "Keebart Studio — native desktop configurator for Keebart QMK and ZMK keyboards";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      release = builtins.fromJSON (builtins.readFile ./release.json);

      pname = "keebart-studio";
      version = release.version;
      tag = release.tag;
      filename = release.appimage.filename;

      src = pkgs.fetchurl {
        url = "https://github.com/Keebart/keebart-studio-releases/releases/download/${tag}/${filename}";
        hash = release.appimage.sri;
      };

      appimageContents = pkgs.appimageTools.extractType2 {
        inherit pname version src;
      };

      package = pkgs.appimageTools.wrapType2 {
        inherit pname version src;

        extraPkgs = pkgs: [
          pkgs.libxkbcommon
          pkgs.wayland
          pkgs.libGL
          pkgs.xdg-utils
        ];

        extraInstallCommands = ''
          install -Dm444 \
            "${appimageContents}/usr/share/doc/keebart-studio/70-keebart-studio.rules" \
            "$out/lib/udev/rules.d/70-keebart-studio.rules"

          install -Dm444 \
            "${appimageContents}/keebart-studio.desktop" \
            "$out/share/applications/keebart-studio.desktop"
          sed -i "s|^Exec=keebart-studio$|Exec=$out/bin/keebart-studio|" \
            "$out/share/applications/keebart-studio.desktop"

          install -Dm444 \
            "${appimageContents}/keebart-studio.png" \
            "$out/share/icons/hicolor/512x512/apps/keebart-studio.png"

          mkdir -p "$out/share/doc/keebart-studio"
          cp -r --no-preserve=mode \
            "${appimageContents}/usr/share/doc/keebart-studio/." \
            "$out/share/doc/keebart-studio/"
        '';

        meta = {
          description = "Configure your Keebart keyboard";
          homepage = "https://www.keebart.com/studio";
          platforms = [ "x86_64-linux" ];
          mainProgram = "keebart-studio";
        };
      };
    in
    {
      packages.${system} = {
        keebart-studio = package;
        default = package;
      };

      apps.${system}.default = {
        type = "app";
        program = "${package}/bin/keebart-studio";
      };

      overlays.default = final: prev: {
        keebart-studio = self.packages.${final.stdenv.hostPlatform.system}.keebart-studio;
      };

      nixosModules = {
        keebart-studio = { config, lib, pkgs, ... }:
          let
            cfg = config.programs.keebart-studio;
          in
          {
            options.programs.keebart-studio = {
              enable = lib.mkEnableOption "Keebart Studio keyboard configurator and USB udev rules";
              package = lib.mkOption {
                type = lib.types.package;
                default = self.packages.${pkgs.stdenv.hostPlatform.system}.keebart-studio;
                description = "The Keebart Studio package to install.";
              };
            };

            config = lib.mkIf cfg.enable {
              environment.systemPackages = [ cfg.package ];
              services.udev.packages = [ cfg.package ];
            };
          };
        default = self.nixosModules.keebart-studio;
      };
    };
}
