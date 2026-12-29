{
  config,
  pkgs,
  ...
}:

let
  p = config.retro.palette;

  # The spectrum on the music screen (Spectrum.qml). cava reads the default
  # output's monitor and prints one line per frame: `bands` levels from 0 to
  # 1000, each followed by ';'. It goes quiet after two seconds of silence,
  # which leaves the peak envelope (Music.qml) time to fall.
  spectrum = {
    bands = 56;
    low = 50;
    high = 16000;
  };
  cavaConfig = pkgs.writeText "cava.conf" ''
    [general]
    framerate = 60
    bars = ${toString spectrum.bands}
    autosens = 1
    sleep_timer = 2
    lower_cutoff_freq = ${toString spectrum.low}
    higher_cutoff_freq = ${toString spectrum.high}

    [input]
    method = pipewire
    source = auto

    [output]
    method = raw
    raw_target = /dev/stdout
    data_format = ascii
    ascii_max_range = 1000
    bar_delimiter = 59
    frame_delimiter = 10
    channels = mono
    mono_option = average

    [smoothing]
    noise_reduction = 0.7
  '';

  # Nix owns the colours; the QML reads them from this generated singleton.
  configQml = pkgs.writeText "Config.qml" ''
    pragma Singleton

    import QtQuick
    import Quickshell

    Singleton {
        readonly property color bg: "${p.bg}"
        readonly property color panel: "${p.panel}"
        readonly property color dim: "${p.dim}"
        readonly property color mid: "${p.mid}"
        readonly property color fg: "${p.fg}"
        readonly property color hot: "${p.hot}"
        readonly property color alert: "${p.alert}"
        readonly property var terminal: ${builtins.toJSON config.retro.terminal}
        readonly property var cava: ["${pkgs.cava}/bin/cava", "-p", "${cavaConfig}"]
        readonly property var spectrum: ${builtins.toJSON spectrum}
        readonly property string curl: "${pkgs.curl}/bin/curl"
    }
  '';

  retroShell = pkgs.runCommandLocal "retro-shell" { } ''
    cp -r ${./retro/shell} $out
    chmod -R u+w $out
    cp ${configQml} $out/Config.qml
  '';
in
{
  # Started by niri (exec-once.nix), so it only runs in the niri session.
  programs.quickshell = {
    enable = true;
    configs.retro = retroShell;
    activeConfig = "retro";
  };

  fonts.fontconfig.enable = true;
  home.packages = [ pkgs.glasstty-ttf ];
}
