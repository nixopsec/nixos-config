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
    papirus-icon-theme
    firefox
    tor-browser
    onlyoffice-desktopeditors
    steam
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
    tree
    vesktop
    prismlauncher
    qbittorrent
    thunar
    obsidian
    telegram-desktop
    android-studio
    android-tools
    jetbrains.idea
    obs-studio
    kdePackages.kdenlive
    appimage-run
    electron
    nodejs
    wine
    kdePackages.filelight
    python3
    renpy
    cargo
    opencode
    zed-editor
    ollama
    llama-cpp
  ];
}
