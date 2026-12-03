{ config, lib, pkgs, ... }:
{
  # the laptop runs as an always-on server with the lid shut, so never suspend on lid close or idle.
  services.logind.settings.Login = {
    HandleLidSwitch = "ignore";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
    IdleAction = "ignore";
  };
  systemd.sleep.settings.Sleep = {
    AllowSuspend = "no";
    AllowHibernation = "no";
    AllowHybridSleep = "no";
    AllowSuspendThenHibernate = "no";
  };

  # turn the backlight off after a minute so the panel doesn't burn power with the lid open.
  boot.kernelParams = [ "consoleblank=60" ];

  # scales cpu frequency to load; the main saving over the pc.
  services.power-profiles-daemon.enable = false;
  services.tlp = {
    enable = true;
    settings = {
      CPU_SCALING_GOVERNOR_ON_AC = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_power";
      # it's plugged in permanently: stop charging at 80% to spare the battery.
      # only takes effect on laptops whose firmware supports it (ThinkPads, most Dells/ASUS/Lenovo).
      START_CHARGE_THRESH_BAT0 = 75;
      STOP_CHARGE_THRESH_BAT0 = 80;
      # don't let usb/wifi power saving drop ssh sessions.
      USB_AUTOSUSPEND = 0;
      WIFI_PWR_ON_AC = "off";
    };
  };
}
