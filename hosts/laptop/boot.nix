{ config, lib, pkgs, ... }:
{
  boot = {
    loader = {
      grub = {
        enable = true;
        efiSupport = true;
        efiInstallAsRemovable = true;
        device = "nodev";
      };
      efi = {
        efiSysMountPoint = "/boot";
      };
      timeout = 4;
    };
  };
}
