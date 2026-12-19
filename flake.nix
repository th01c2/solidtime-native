{
  description = "Unofficial native Solidtime client for Linux and Android";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = function:
        nixpkgs.lib.genAttrs systems (system: function nixpkgs.legacyPackages.${system});

      buildPackage = pkgs:
        {
          endpoint ? "https://app.solidtime.io",
          clientId ? "9c994748-c593-4a6d-951b-6849c829bc4e",
          redirectUri ? "solidtime://oauth/callback",
        }:
        pkgs.flutter.buildFlutterApplication (finalAttrs: {
          pname = "solidtime-native";
          version = "1.0.0";

          src = nixpkgs.lib.cleanSourceWith {
            src = ./.;
            filter = path: type:
              let name = baseNameOf (toString path);
              in !(builtins.elem name [
                ".dart_tool"
                ".git"
                ".gradle"
                ".idea"
                "build"
              ]);
          };

          pubspecLock = nixpkgs.lib.importJSON ./pubspec.lock.json;

          buildInputs = [
            pkgs.glib
            pkgs.gtk3
            pkgs.libsecret
          ];

          flutterBuildFlags = [
            "--dart-define=SOLIDTIME_ENDPOINT=${endpoint}"
            "--dart-define=SOLIDTIME_CLIENT_ID=${clientId}"
            "--dart-define=SOLIDTIME_REDIRECT_URI=${redirectUri}"
          ];

          # nixpkgs' default build phase expands `$flutterBuildFlags` as a
          # scalar, which drops every element after "--release". Expand the
          # structured-attrs array explicitly so all --dart-define flags reach
          # the Flutter compiler.
          buildPhase = ''
            runHook preBuild

            mkdir -p build/flutter_assets/fonts
            flutter build linux -v --split-debug-info="$debug" "''${flutterBuildFlags[@]}"

            runHook postBuild
          '';

          postInstall = ''
            install -Dm644 linux/io.github.th01c2.solidtime_native.desktop \
              "$out/share/applications/io.github.th01c2.solidtime_native.desktop"
            install -Dm644 assets/icon/solidtime-native.svg \
              "$out/share/icons/hicolor/scalable/apps/solidtime-native.svg"
            install -Dm644 assets/icon/solidtime-native.png \
              "$out/share/icons/hicolor/512x512/apps/solidtime-native.png"
          '';

          meta = {
            description = "Unofficial native Solidtime time-tracking client";
            homepage = "https://github.com/th01c2/solidtime-native";
            license = nixpkgs.lib.licenses.mit;
            platforms = nixpkgs.lib.platforms.linux;
            mainProgram = "solidtime-native";
          };
        });
    in
    {
      packages = forAllSystems (pkgs: {
        default = buildPackage pkgs { };
        solidtime-native = buildPackage pkgs { };
      });

      lib = forAllSystems (pkgs: {
        mkPackage = buildPackage pkgs;
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            clang
            cmake
            file
            flutter
            glib.dev
            gtk3.dev
            libsecret.dev
            ninja
            pkg-config
            yq-go
          ];

          PKG_CONFIG_PATH = pkgs.lib.concatStringsSep ":" [
            "${pkgs.libsecret.dev}/lib/pkgconfig"
            "${pkgs.gtk3.dev}/lib/pkgconfig"
            "${pkgs.glib.dev}/lib/pkgconfig"
          ];
        };
      });
    };
}
