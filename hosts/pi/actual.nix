{ config, pkgs, nixpkgs, ... }:
let
  # The budget was created with 26.10, and the pi's stable nixpkgs has an older
  # Actual that can't open it. Also has to match the AI image in hosts/pc/actual-ai.nix.
  unstable = import nixpkgs { system = pkgs.stdenv.hostPlatform.system; };

  # Same key as Home Assistant's PC power switch.
  actualCategorise = pkgs.writeShellApplication {
    name = "actual-categorise";
    runtimeInputs = [ pkgs.openssh pkgs.wakeonlan pkgs.coreutils ];
    excludeShellChecks = [ "SC2029" "SC2016" ]; # which side of the ssh expands is intended
    text = ''
      ssh_opts=(-i ${config.sops.secrets.ssh_pi_to_pc.path} -o IdentitiesOnly=yes
        -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new
        -o ServerAliveInterval=30)
      pc() { ssh "''${ssh_opts[@]}" steph@192.168.0.50 "$@"; }

      woken=false
      if ! pc true 2>/dev/null; then
        echo "Waking the pc..."
        woken=true
        for _ in $(seq 36); do
          wakeonlan -i 192.168.0.255 04:7c:16:74:97:b4 >/dev/null
          sleep 5
          if pc true 2>/dev/null; then break; fi
        done
        pc true || { echo "The pc did not come up."; exit 1; }
      fi

      # The pc sees this machine's Actual on its own localhost for as long as this ssh
      # is open. The login session also stops idle-shutdown.py from powering it off.
      echo "Categorising, about 3 seconds per new transaction..."
      status=0
      ssh "''${ssh_opts[@]}" -o ExitOnForwardFailure=yes \
        -R 127.0.0.1:5006:127.0.0.1:5006 steph@192.168.0.50 '
          sudo systemctl start actual-ai.service; rc=$?
          id=$(systemctl show -p InvocationID --value actual-ai.service)
          sudo journalctl _SYSTEMD_INVOCATION_ID="$id" -o cat --no-pager | grep "^SUMMARY\|not reachable"
          exit $rc' || status=$?
      if [ "$status" != 0 ]; then
        echo "It failed. On the pc: journalctl -u actual-ai"
      fi

      # Leave the pc as it was found, unless someone has logged in meanwhile. Checked a
      # few times because Home Assistant's GPU sensor logs in briefly every minute.
      if $woken; then
        for _ in 1 2 3; do
          if [ "$(pc 'loginctl list-sessions --no-legend | grep -vc manager')" -le 1 ]; then
            echo "Turning the pc off again."
            pc 'sudo systemctl poweroff' || true
            exit "$status"
          fi
          sleep 5
        done
        echo "Someone is logged in to the pc, so it stays on."
      fi
      exit "$status"
    '';
  };
in
{

  # Actual Budget. Bound to localhost; reach it from another device over an ssh tunnel:
  #   ssh -N -L 5006:127.0.0.1:5006 stephs-pi   then http://localhost:5006
  # The web app only loads over HTTPS or on localhost, so opening the port on the
  # LAN would not work.
  # Data is in /var/lib/private/actual (/var/lib/actual is a symlink to it).
  services.actual = {
    enable = true;
    package = unstable.actual-server;
    settings = {
      hostname = "127.0.0.1"; # module default is "::"
      port = 5006;
    };
  };

  environment.systemPackages = [ actualCategorise ];

}
