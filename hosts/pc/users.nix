{ config, lib, pkgs, ... }:
{
    security = {
        sudo.wheelNeedsPassword = false;
    };

  users = {
    mutableUsers = false; 
    users = {
      root = {
        hashedPassword = "$6$nYgn7Rp9uphLfFrf$WWhAPMGBrFa3N7MlwEPJW4YCgDfIDVMC5icdy0EzBKiar1kswBGbZ47FTN0/AdsHOmGxwKlvHg9.8aF7bOEO11";
      };
      steph = {
        isNormalUser = true;
        extraGroups = [ "wheel" "networkmanager" ];
        hashedPassword = "$6$i35KSPv2Qfy3bVcG$EOw6Ekf6wEkBw7um1SPa9xoM8OAd3Fy0de3AQHqYjhegXVCzBp4XO.juI2/5HkPL8QNhEdNLBc9mcZW0aOVM81";
        openssh.authorizedKeys.keys = [
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOnG6J0/Ekn3UMcf2wxaN02CrT5U10FCVaZWGHTOjXMP stephank179@gmail.com"
          # stephs-laptop; private half is the ssh_pc sops secret.
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINRet8vwvlkUSOEu/lJP7SBYsDBC/fc46ts4cDVMsJVI steph@stephs-laptop -> stephs-pc"
          # stephs-pi; private half is the ssh_pi_to_pc sops secret.
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIL//AqvO4116eVoER/RoEiglQikDz8j+vrzqfcR9R5WM steph@stephs-pi -> stephs-pc"
        ];
      };
    };
  };
}