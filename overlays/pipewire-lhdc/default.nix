{ lib, ... }:

final: prev:
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  liblhdcv5 = final.callPackage ./liblhdcv5.nix { };

  # Use the same LHDC-enabled PipeWire as the system audio service.
  wireplumber-lhdc = prev.wireplumber.override { pipewire = final.pipewire-lhdc; };

  # FIXME(nixpkgs): Replace this override with nixpkgs' PipeWire package once
  # it enables LHDC and packages liblhdcv5. Track package availability with:
  #   nix search nixpkgs lhdc
  # The patches are the complete upstream LHDC v5 series missing from 1.6.8.
  pipewire-lhdc = prev.pipewire.overrideAttrs (old: {
    pname = "pipewire-lhdc";
    patches = (old.patches or [ ]) ++ [
      (prev.fetchpatch {
        url = "https://github.com/PipeWire/pipewire/commit/eee19d3ed5ea.patch";
        hash = "sha256-kunjl7FUDO37QzeDNu66CiemIyq+QTBuYPoZH3DH7WI=";
      })
      (prev.fetchpatch {
        url = "https://github.com/PipeWire/pipewire/commit/641631fa6ed0.patch";
        hash = "sha256-FPZy1f9mFajy+V9fK9Y3d8x7FMbMDg6U6ZD/DD9O2z0=";
      })
      (prev.fetchpatch {
        url = "https://github.com/PipeWire/pipewire/commit/08a92f017e51.patch";
        hash = "sha256-D3hKK13qrZXqQ/lJ/CRb9DYvmUfvhJ2WavUeILUnZXg=";
      })
      (prev.fetchpatch {
        url = "https://github.com/PipeWire/pipewire/commit/f300f5992571.patch";
        hash = "sha256-ti268rEJ+QmAlfSHRmOrTMXaHLfR58Od8XPO0gx0sig=";
      })
    ];
    buildInputs = (old.buildInputs or [ ]) ++ [ final.liblhdcv5 ];
    mesonFlags = (old.mesonFlags or [ ]) ++ [ (lib.mesonEnable "bluez5-codec-lhdc" true) ];
  });
}
