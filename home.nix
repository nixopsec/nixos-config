{
  config,
  pkgs,
  inputs,
  ...
}:

{
  imports = [
    ./modules/programs
    ./modules/flakes
    ./profile/desktop/niri
  ];

  home.username = "wardar";
  home.homeDirectory = "/home/wardar";
  home.stateVersion = "26.05";
  home.enableNixpkgsReleaseCheck = false;

  home.packages = with pkgs; [
    htop
    slurp
    wl-clipboard
    grim
    firefox
    tor-browser
    onlyoffice-desktopeditors
    fastfetch
    zapzap
    alacritty
    ghostty
    vlc
    kdePackages.gwenview
    yt-dlp
    ffmpeg
    cliphist
    bibata-cursors
    krita
    vesktop
    qbittorrent
    thunar
    android-tools
    obs-studio
    electron
    kdePackages.filelight
  ];
}
