{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # for system
    grim
    slurp
    wl-clipboard
    cliphist
    thunar
    papirus-icon-theme
    bibata-cursors

    # cli
    alacritty
    ghostty
    htop
    tree
    yt-dlp
    ffmpeg
    appimage-run

    # internet
    tor-browser
    telegram-desktop
    zapzap
    vesktop
    qbittorrent

    # Media
    vlc
    kdePackages.gwenview
    krita
    obs-studio
    kdePackages.kdenlive

    # Office
    onlyoffice-desktopeditors
    obsidian
    kdePackages.filelight

    # Games
    prismlauncher
    wine

    # Dev
    zed-editor
    opencode
    android-tools

    # Local
    ollama
    llama-cpp
  ];
}
