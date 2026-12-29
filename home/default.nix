{
  imports = [
    ./packages.nix
    ./programs
    ./desktop
  ];

  home.username = "wardar";
  home.homeDirectory = "/home/wardar";
  home.stateVersion = "26.05";
  home.enableNixpkgsReleaseCheck = false;
}
