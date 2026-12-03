{ config, osConfig, pkgs, ... }:

{

  home.packages = [
    # `claude-attach [project]`: attach to the claude-server@<project> service's tmux session.
    # See docs/claude-server.md.
    (pkgs.writeShellApplication {
      name = "claude-attach";
      runtimeInputs = [ pkgs.tmux ];
      text = ''exec tmux -S "/run/claude-server/''${1:-kla-ficl}/tmux" attach'';
    })
    # `wake-pc`: wake stephs-pc (the 3090) over the LAN and wait until ssh answers.
    # needs Wake-on-LAN on the pc's enp4s0 (hosts/pc/networking.nix) and in its BIOS.
    (pkgs.writeShellApplication {
      name = "wake-pc";
      runtimeInputs = [ pkgs.wakeonlan pkgs.openssh pkgs.coreutils ];
      text = ''
        if ssh -o ConnectTimeout=3 -o BatchMode=yes stephs-pc true 2>/dev/null; then
          echo "stephs-pc is already up"; exit 0
        fi
        wakeonlan -i 192.168.0.255 04:7c:16:74:97:b4
        for _ in $(seq 60); do
          sleep 5
          if ssh -o ConnectTimeout=3 -o BatchMode=yes stephs-pc true 2>/dev/null; then
            echo "stephs-pc is up"; exit 0
          fi
        done
        echo "stephs-pc did not answer ssh within 5 min" >&2; exit 1
      '';
    })
    # for one-off scripts and probing; projects use uv-managed pythons.
    pkgs.python3
    pkgs.jq
  ];

  # university machines. mlp is only reachable through the informatics jumphost.
  programs.ssh.settings = {
    # the old server. key is the ssh_pc sops secret; its public half is in hosts/pc/users.nix.
    # home network address, from the router's DHCP reservation (see hosts/pc/networking.nix).
    stephs-pc = {
      HostName = "192.168.0.50";
      User = "steph";
      IdentityFile = osConfig.sops.secrets.ssh_pc.path;
      IdentitiesOnly = true;
    };
    jumphost = {
      HostName = "staff.ssh.inf.ed.ac.uk";
      User = "s2764478";
      GSSAPIAuthentication = true;
      GSSAPIDelegateCredentials = true;
    };
    mlp = {
      # full name so Kerberos can find the host's service principal.
      HostName = "mlp.inf.ed.ac.uk";
      User = "s2764478";
      ProxyJump = "jumphost";
      GSSAPIAuthentication = true;
      GSSAPIDelegateCredentials = true;
    };
    mlp1 = {
      # full name so Kerberos can find the host's service principal.
      HostName = "mlp1.inf.ed.ac.uk";
      User = "s2764478";
      ProxyJump = "jumphost";
      GSSAPIAuthentication = true;
      GSSAPIDelegateCredentials = true;
    };
    # EIDF GPU service. the k8s login node is only reachable through the EIDF gateway.
    eidf-gateway = {
      HostName = "eidf-gateway.epcc.ed.ac.uk";
      User = "s2764478-infk8s";
      IdentityFile = osConfig.sops.secrets.ssh_eidf.path;
      IdentitiesOnly = true;
      ControlMaster = "auto";
      ControlPath = "~/.ssh/master-%r@%n:%p";
      ControlPersist = "yes";
    };
    eidf-infk8s = {
      HostName = "10.24.7.178";
      User = "s2764478-infk8s";
      ProxyJump = "eidf-gateway";
      IdentityFile = osConfig.sops.secrets.ssh_eidf.path;
      IdentitiesOnly = true;
      ControlMaster = "auto";
      ControlPath = "~/.ssh/master-%r@%n:%p";
      ControlPersist = "yes";
    };
  };

}