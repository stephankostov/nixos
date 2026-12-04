{ config, osConfig, pkgs, ... }:

{

  programs.ssh.settings = {
    # key is the ssh_pi_to_laptop sops secret; its public half is in hosts/laptop/users.nix.
    # home network address. pin it with a DHCP reservation on the router so it doesn't change.
    stephs-laptop = {
      HostName = "192.168.0.240";
      User = "steph";
      IdentityFile = osConfig.sops.secrets.ssh_pi_to_laptop.path;
      IdentitiesOnly = true;
    };
    # key is the ssh_pi_to_pc sops secret; its public half is in hosts/pc/users.nix.
    # home network address, from the router's DHCP reservation (see hosts/pc/networking.nix).
    stephs-pc = {
      HostName = "192.168.0.50";
      User = "steph";
      IdentityFile = osConfig.sops.secrets.ssh_pi_to_pc.path;
      IdentitiesOnly = true;
    };
  };

}
