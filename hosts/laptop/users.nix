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
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPybecq/XRj0AsiYxnuZmtUoXHjZC/el4712YM5C8T2C steph@Stephans-MacBook-Pro.local -> stephs-laptop"
          # stephs-pc; private half is the ssh_laptop sops secret.
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINbWoPwWi6QXn9TPet23lQqMMkxRxz9DrW2I5SWbWEzj steph@stephs-pc -> stephs-laptop"
          # stephs-pi; private half is the ssh_pi_to_laptop sops secret.
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBFqpTkLbaN113LiPolFrsnCwubKutS2mYkkUb0+wCut steph@stephs-pi -> stephs-laptop"
        ];
      };
    };
  };
}
