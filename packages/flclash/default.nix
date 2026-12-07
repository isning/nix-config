{ pkgs }:
let
  version = "0.9.5";
  arm = pkgs.stdenv.hostPlatform.isAarch64;
  arch = if arm then "arm64" else "amd64";
  src = pkgs.fetchurl {
    url = "https://github.com/chen08209/FlClash/releases/download/v${version}/FlClash-${version}-linux-${arch}.AppImage";
    sha256 =
      if arm then
        "31758bc37bbd4d86b59d7ce7a52b3bf4678a397d77649d25d4ac819f65b6e0be"
      else
        "aea1c4b7646b3149512369347e80abd1a7f05e1a7340d13750a4984125a789ef";
  };
  contents = pkgs.appimageTools.extract {
    pname = "flclash";
    inherit version src;
  };
  helper = pkgs.stdenvNoCC.mkDerivation {
    pname = "flclash-helper";
    inherit version;
    dontUnpack = true;
    dontStrip = true;
    dontAutoPatchelf = true;
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [ pkgs.stdenv.cc.cc.lib ];
    installPhase = ''
      mkdir -p "$out/bin"
      cp ${contents}/FlClashHelperService ${contents}/FlClashCore "$out/bin/"
      chmod u+w "$out/bin/FlClashHelperService"
      autoPatchelf "$out/bin/FlClashHelperService"
    '';
  };
  bundle =
    pkgs.runCommand "flclash-${version}-bundle"
      {
        nativeBuildInputs = [ pkgs.autoPatchelfHook ];
        buildInputs = with pkgs; [
          gtk3
          libepoxy
          libglvnd
          libx11
          stdenv.cc.cc.lib
        ];
        dontAutoPatchelf = true;
      }
      ''
        mkdir -p "$out"
        cp -r ${contents}/. "$out/"
        chmod u+w "$out" "$out/FlClash" "$out/lib" "$out/lib/"*.so
        unlink "$out/FlClashHelperService"
        cp ${helper}/bin/FlClashHelperService "$out/FlClashHelperService"
        addAutoPatchelfSearchPath "$out/usr/lib"
        autoPatchelf "$out/FlClash" "$out/lib"
      '';
  appId = "com.follow.clash";
  desktop = pkgs.makeDesktopItem {
    name = appId;
    desktopName = "FlClash";
    exec = "flclash %u";
    icon = appId;
    startupNotify = true;
    startupWMClass = appId;
    mimeTypes = [
      "x-scheme-handler/clash"
      "x-scheme-handler/clashmeta"
      "x-scheme-handler/flclash"
    ];
    categories = [ "Network" ];
  };
in
pkgs.runCommand "flclash-${version}"
  {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    passthru = { inherit bundle; };
    meta = {
      mainProgram = "flclash";
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
      ];
    };
  }
  ''
    makeWrapper "${bundle}/FlClash" "$out/bin/flclash" \
      --unset APPIMAGE \
      --prefix LD_LIBRARY_PATH : "${bundle}/lib:${bundle}/usr/lib:${pkgs.libglvnd}/lib"
    install -Dm644 ${desktop}/share/applications/${appId}.desktop \
      "$out/share/applications/${appId}.desktop"
    for size in 128x128 256x256; do
      icon="$out/share/icons/hicolor/$size/apps"
      mkdir -p "$icon"
      ${pkgs.buildPackages.imagemagick}/bin/magick ${contents}/FlClash.png \
        -resize "$size" "$icon/${appId}.png"
    done
  ''
