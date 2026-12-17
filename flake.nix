{
  description = "A devShell example";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-25-11.url = "github:NixOS/nixpkgs/nixos-25.11";
    kast-lsp.url = "git+https://github.com/kast-lang/kast?ref=self-host&submodules=1";
    geng.url = "git+https://github.com/kast-lang/geng?submodules=1";
    geng.inputs.nixpkgs.follows = "nixpkgs";
    # geng.url = "git+file:///home/kuviman/projects/kast-lang/geng?submodules=1";
    flake-utils.url = "github:numtide/flake-utils";
    nix-filter.url = "github:numtide/nix-filter";
    tcc-overlay.url = "github:vesdev/tcc-overlay/7d80aa0898c8c78536fb13881b29abd751644d30";
    tcc-overlay.inputs.nixpkgs.follows = "nixpkgs";
    fmod-ks.url = "github:vesdev/fmod-ks";
    fmod-ks.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs:
    inputs.flake-utils.lib.eachDefaultSystem (system:
      let
        overlays = [ inputs.tcc-overlay.overlays.default ];
        SERVER_ADDRESS = "15.204.212.176:5555";
        nix-filter = inputs.nix-filter.lib;
        pkgs-25-11 = import inputs.nixpkgs-25-11 { inherit system; };
        pkgs = import inputs.nixpkgs { inherit system overlays; };
        geng = inputs.geng.packages.${system}.geng;
        fmod-ks = inputs.fmod-ks.packages.${system};
        emscripten = pkgs-25-11.emscripten;
        sdl3-win = with pkgs.pkgsCross.mingwW64;
          sdl3.overrideAttrs
            (prev: {
              cmakeFlags = prev.cmakeFlags ++ [
                (lib.cmakeBool "WINDOWS" true)
                (lib.cmakeBool "SDL_OPENGL" true)
                (lib.cmakeBool "SDL_VIDEO" true)
                # (lib.cmakeBool "SDL_STATIC" true)
                # (lib.cmakeBool "SDL_SHARED" false)
              ];
            });
        game-c-source = with pkgs; stdenv.mkDerivation {
          name = "scale-to-space-c-source";
          src = nix-filter {
            root = ./.;
            include = [
              "deps"
              "src"
              "net"
              "gltf"
            ];
          };
          nativeBuildInputs = [ geng ];
          buildPhase = ''
            export SERVER_ADDRESS="${SERVER_ADDRESS}"
            export FMOD_KS_PATH="${fmod-ks.default}"
            geng transpile-to-c
          '';
          installPhase = ''
            mkdir -p $out
            cp target/compiled/main.c $out/main.c
          '';
        };
        windows-dep-attrs = with pkgs.pkgsCross.mingwW64; {
          nativeBuildInputs = [
            libGL
            gcc
            pkgs.just
            geng
          ];
          propagatedBuildInputs = [
            (glew.overrideAttrs {
              meta.platforms = [ "x86_64-windows" ];
              buildInputs = [ ];
              propagatedBuildInputs = [ ];
            })
            windows.pthreads
            libbacktrace
            sdl3-win
            (sdl3-image.overrideAttrs
              (prev: {
                cmakeFlags = [
                  # fail when a dependency could not be found
                  (lib.cmakeBool "SDLIMAGE_STRICT" true)
                  # disable shared dependencies as they're opened at runtime using SDL_LoadObject otherwise.
                  (lib.cmakeBool "SDLIMAGE_DEPS_SHARED" false)
                  # enable stb conditionally
                  (lib.cmakeBool "SDLIMAGE_BACKEND_STB" false)
                  # enable imageio backend
                  (lib.cmakeBool "SDLIMAGE_BACKEND_IMAGEIO" false)
                  # enable tests
                  (lib.cmakeBool "SDLIMAGE_TESTS" false)
                  # enable jxl
                  (lib.cmakeBool "SDLIMAGE_JXL" false)
                  (lib.cmakeBool "SDLIMAGE_JPG" false)
                  (lib.cmakeBool "SDLIMAGE_TIF" false)
                  (lib.cmakeBool "SDLIMAGE_WEBP" false)
                  # disable avif on darwin (see https://github.com/NixOS/nixpkgs/issues/400910)
                  (lib.cmakeBool "SDLIMAGE_AVIF" false)
                ];
                buildInputs = [ sdl3-win libpng ];
              }))
            (sdl3-mixer.overrideAttrs {
              meta.platforms = [ "x86_64-windows" ];
              buildInputs = [ sdl3-win libogg ];
              propagatedBuildInputs = [ ];
              postPatch = null;
              cmakeFlags = [
                # "-DBUILD_SHARED_LIBS=OFF"
                "-DSDLMIXER_OPUS=OFF"
              ];
            })
          ];
        };
        game-win = with pkgs.pkgsCross.mingwW64; stdenv.mkDerivation (windows-dep-attrs // {
          name = "scale-to-space";
          src = nix-filter {
            root = ./.;
            include = [
              "blend-parser"
              "net"
              ".justfile"
              "assets"
            ];
          };
          FMOD_SDK = fmod-ks.default.sdk.windows;
          buildPhase = ''
            mkdir -p target/compiled
            geng exec just build-windows-do ${game-c-source}/main.c
          '';
          installPhase = ''
            set -e
            mkdir -p $out/bin
            cp target/compiled/main.exe $out/bin/ScaleToSpace.exe
            cp $FMOD_SDK/api/*/lib/x64/*.dll $out/bin/
            cp -r assets $out/bin/
            cp -r ${geng}/assets $out/bin/assets/geng
          '';
        });
      in
      {
        packages = {
          inherit
            game-c-source
            game-win
            ;
        };
        devShells.default = with pkgs;
          mkShell
            {
              packages = [
                geng
                (pkgs.writeShellScriptBin "kast-lsp" ''
                  exec ${inputs.kast-lsp.packages.${system}.kast}/bin/kast lsp "$@"
                '')
                rlwrap
                nixfmt
                nodejs
                just
                caddy
                inotify-tools
                valgrind
                emscripten
                butler
                python314Packages.websockify
                xhost
                clang-tools
                renderdoc
                fmod-ks.get-fmod
                fmod-ks.default.runtimeLibs
              ];

              shellHook = ''
                export CFLAGS="$CFLAGS ${pkgs.lib.concatStringsSep " " (fmod-ks.default.cflags { sdk = "$PWD/fmod/linux"; })}"
              '';

              FMOD_KS_PATH = "${fmod-ks.default}";
              LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath fmod-ks.default.runtimeLibs;
              inherit SERVER_ADDRESS;
            };
      });
}

