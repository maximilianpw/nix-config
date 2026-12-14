{
  pkgs,
  lib,
  ...
}: let
  converter = pkgs.fetchFromGitHub {
    owner = "antoinecellerier";
    repo = "speaker-tuning-to-easyeffects";
    tag = "v2026.11.1";
    hash = "sha256-qGfL/dTMQzLntlLf9tH0MV2FX8KvWMAiuT/MU4+BpHg=";
  };

  # Framework's Windows tuning for the Intel Series 3 ALC285 (F111:000F),
  # extracted in https://github.com/antoinecellerier/speaker-tuning-to-easyeffects/issues/73.
  tuning = pkgs.fetchurl {
    url = "https://github.com/user-attachments/files/31421115/DEV_0285_SUBSYS_F111000F_PCI_SUBSYS_000FF111.xml";
    hash = "sha256-MMnDj+Iawy5XhcXvzuDSD36wz9YnHVnHIUlt5zX5sAg=";
  };

  plugins = [pkgs.lsp-plugins];
  python = pkgs.python3.withPackages (ps: [ps.numpy ps.scipy]);
  speakerConfig =
    pkgs.runCommand "framework-13-pro-speakers" {
      nativeBuildInputs = [python pkgs.lilv pkgs.pipewire];
      LV2_PATH = lib.makeSearchPath "lib/lv2" plugins;
    } ''
      export HOME="$TMPDIR"
      python ${converter}/dolby_to_pipewire.py ${tuning} \
        --variant balanced --no-activate \
        --target-sink alsa_output.pci-0000_00_1f.3.analog-stereo \
        --speaker-port-hook on \
        --pipewire-confd-dir "$out/share/pipewire/pipewire.conf.d" \
        --wireplumber-scripts-dir "$out/share/wireplumber/scripts" \
        --wireplumber-confd-dir "$out/share/wireplumber/wireplumber.conf.d"
    '';
in {
  services.pipewire = {
    extraLv2Packages = plugins;
    # The speakers and headphone jack share a sink. WirePlumber loads the
    # port bypass hook and NixOS picks up this package's PipeWire drop-in too.
    wireplumber.configPackages = [speakerConfig];
  };
}
