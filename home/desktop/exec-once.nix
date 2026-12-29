_: {
  wayland.windowManager.niri.settings._children = [
    { spawn-at-startup = "AyuGram"; }
    {
      spawn-at-startup = [
        "qs"
        "-c"
        "retro"
      ];
    }
    { spawn-at-startup = "nm-applet"; }
  ];
}
