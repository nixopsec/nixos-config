# Intel graphics, bluetooth, power and battery.
{ pkgs, ... }:
{
  hardware.graphics = {
    enable = true;
    enable32Bit = true;

    extraPackages = with pkgs; [
      intel-media-driver
      vulkan-loader
      vulkan-validation-layers
      vulkan-tools # adds vulkaninfo, vkcube for testing
      intel-compute-runtime
      intel-vaapi-driver
    ];

    extraPackages32 = with pkgs; [
      intel-media-driver
      vulkan-loader
    ];
  };

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "iHD";
  };

  hardware.bluetooth.enable = true;

  services.power-profiles-daemon.enable = true;
  # Battery state for the quickshell bar and lock screen.
  services.upower.enable = true;

  # Stop charging at 80% to spare the battery.
  systemd.services.battery-charge-limit = {
    description = "Set battery charge limit";
    wantedBy = [ "multi-user.target" ];
    # No After=power-profiles-daemon.service: that unit orders itself after
    # multi-user.target, which wants this one, so it made an ordering cycle that
    # failed `nh os switch` whenever both units changed at once.

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };

    script = ''
      limit="/sys/class/power_supply/BAT0/charge_control_end_threshold"

      if [ -w "$limit" ]; then
        echo 80 > "$limit"
      else
        echo "Battery charge-limit interface not available: $limit" >&2
        exit 1
      fi
    '';
  };
}
