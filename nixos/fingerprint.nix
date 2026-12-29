# Fingerprint reader (FocalTech 2808:a99a, supported by stock libfprint).
# Enrol with `sudo fprintd-enroll wardar`. This turns fingerprint on for sudo
# (finger first, password after a timeout or failed scans), polkit and su.
{ config, pkgs, ... }:
{
  services.fprintd = {
    enable = true;
    # The focaltech_moc driver turns a bad identify scan into a hard error that
    # also aborts the next action, so every enrol died right after fprintd's
    # duplicate check ("enroll-unknown-error") and a sloppy touch at sudo would
    # fail outright. The patch makes it a normal "scan again".
    package = pkgs.fprintd.override {
      libfprint = pkgs.libfprint.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./fingerprint/focaltech-identify-retry.patch ];
      });
    };
  };

  security.pam.services = {
    # ly runs the login stack once Enter is pressed, so check the typed password
    # before waiting on the reader: a password login stays instant and still
    # unlocks the keyring, and an empty password then a touch logs in by finger.
    login.rules.auth.fprintd.order = config.security.pam.services.login.rules.auth.unix.order + 10;
    # The lock screen (../home/desktop/retro/shell/LockScreen.qml) runs these two
    # side by side, so typing a password never waits on the reader and a touch
    # unlocks at any time.
    retro-lock.fprintAuth = false;
    retro-lock-finger = {
      unixAuth = false;
      fprintAuth = true;
    };
  };
}
