{
  config,
  lib,
  pkgs,
  speaker-tune,
  ...
}:

with lib;

let
  cfgMic = config.hardware.audio.noise-suppression;

  mkMicPack =
    name: opts:
    pkgs.callPackage ./config-packages/noise-suppression.nix {
      inherit name;
      inherit (opts)
        nodeTarget
        description
        attenuationLimit
        tunedPriority
        loopbackPriority
        hidePhysicalNode
        enforcePhysicalVolume
        ;
    };

in
{
  imports = [ speaker-tune.nixosModules.default ];

  options.hardware.audio = {
    noise-suppression = {
      enable = mkEnableOption "hardware-level microphone noise suppression";
      instances = mkOption {
        type = types.attrsOf (
          types.submodule (
            { name, ... }:
            {
              options = {
                enable = mkEnableOption "this instance";
                nodeTarget = mkOption {
                  type = types.str;
                  description = "The physical ALSA source node name (e.g., alsa_input.pci-0000_00_1f.3-platform-skl_had_dsp_generic.HiFi__Mic1__source).";
                };
                description = mkOption {
                  type = types.nullOr types.str;
                  default = null;
                  description = "Display name in settings. If null, auto-generated from hardware name.";
                };
                attenuationLimit = mkOption {
                  type = types.int;
                  default = 100;
                  description = "The maximum amount of noise attenuation in dB. 100 is the maximum suppression.";
                };
                tunedPriority = mkOption {
                  type = types.nullOr types.int;
                  default = null;
                  description = "Optional priority.session for tuned virtual source. null uses PipeWire/WirePlumber default.";
                };
                loopbackPriority = mkOption {
                  type = types.nullOr types.int;
                  default = null;
                  description = "Optional priority.session for loopback virtual source. null uses PipeWire/WirePlumber default.";
                };
                hidePhysicalNode = mkOption {
                  type = types.bool;
                  default = true;
                  description = "Hide physical source node by setting node.hidden and internal media.class.";
                };
                enforcePhysicalVolume = mkOption {
                  type = types.bool;
                  default = true;
                  description = "Force physical source volume to 100% and keep it there.";
                };
              };
            }
          )
        );
        default = { };
      };
    };
  };

  config = mkMerge [
    {
      nixpkgs.overlays = [ speaker-tune.overlays.default ];

      #============================= Audio(PipeWire) =======================

      # PipeWire is a new low-level multimedia framework.
      # It aims to offer capture and playback for both audio and video with minimal latency.
      # It support for PulseAudio-, JACK-, ALSA- and GStreamer-based applications.
      # PipeWire has a great bluetooth support, it can be a good alternative to PulseAudio.
      #     https://nixos.wiki/wiki/PipeWire
      services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
        wireplumber.enable = true;
        extraConfig.pipewire."10-audio-stability" = {
          "context.properties" = {
            "default.clock.quantum" = 1024;
            "default.clock.min-quantum" = 256;
            "cpu.zero.denormals" = true;
          };
        };
      };
      # rtkit is optional but recommended
      security.rtkit.enable = true;
      # Disable pulseaudio, it conflicts with pipewire too.
      services.pulseaudio.enable = false;

      # systemd default LimitMEMLOCK=8M / LimitRTPRIO=0 causes
      # sched_setscheduler() failure in libpipewire-module-rt
      systemd.user.services.pipewire.serviceConfig = {
        LimitMEMLOCK = "infinity";
        LimitRTPRIO = "99";
        LimitNICE = "-20";
      };
      systemd.user.services.pipewire-pulse.serviceConfig = {
        LimitMEMLOCK = "infinity";
        LimitRTPRIO = "99";
        LimitNICE = "-20";
      };
      systemd.user.services.wireplumber.serviceConfig = {
        LimitMEMLOCK = "infinity";
        LimitRTPRIO = "99";
        LimitNICE = "-20";
      };
    }

    (mkIf cfgMic.enable {
      services.pipewire.configPackages = mapAttrsToList mkMicPack (
        filterAttrs (n: v: v.enable) cfgMic.instances
      );
      services.pipewire.wireplumber.configPackages = mapAttrsToList mkMicPack (
        filterAttrs (n: v: v.enable) cfgMic.instances
      );
    })
  ];
}
