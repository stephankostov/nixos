{ config, pkgs, nixpkgs, ... }:
let
  # The budget was created with 26.10, and the pi's stable nixpkgs has an older
  # Actual that can't open it. Also has to match the AI image in hosts/pc/actual-ai.nix.
  unstable = import nixpkgs { system = pkgs.stdenv.hostPlatform.system; };

  certDir = "/var/lib/actual-cert";

  # Makes a one-off authority, signs the server's certificate with it, then throws the
  # authority's key away, so nothing else can ever be signed as trusted by our devices.
  makeCert = pkgs.writeShellApplication {
    name = "actual-make-cert";
    runtimeInputs = [ pkgs.openssl pkgs.coreutils ];
    text = ''
      out=$1
      work=$(mktemp -d)
      trap 'rm -rf "$work"' EXIT
      cd "$work"
      umask 077
      days=820 # Apple devices reject anything over 825
      openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc \
        -keyout ca.key -out ca.crt -days $days -subj "/CN=Actual on stephs-pi" \
        -addext "basicConstraints=critical,CA:TRUE,pathlen:0" \
        -addext "keyUsage=critical,keyCertSign"
      openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc \
        -keyout server.key -out server.csr -subj "/CN=stephs-pi"
      cat > ext <<EOF
      basicConstraints=critical,CA:FALSE
      keyUsage=critical,digitalSignature
      extendedKeyUsage=serverAuth
      subjectAltName=IP:192.168.0.103,IP:10.7.0.1,IP:127.0.0.1,DNS:localhost,DNS:stephs-pi
      EOF
      openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -days $days \
        -extfile ext -out server.crt
      install -m 0600 server.key "$out/server.key"
      install -m 0644 server.crt "$out/server.crt"
      install -m 0644 ca.crt "$out/ca.crt" # last: its presence means the set is complete
    '';
  };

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

      # Public certificate, so the pc can check it is talking to this Actual.
      pc 'sudo install -m 0644 /dev/stdin /run/actual-ca.crt' < ${certDir}/ca.crt

      # The pc sees this machine's Actual on its own localhost for as long as this ssh
      # is open. The login session also stops idle-shutdown.py from powering it off.
      echo "Categorising, about 3 seconds per new transaction..."
      status=0
      ssh "''${ssh_opts[@]}" -o ExitOnForwardFailure=yes \
        -R 127.0.0.1:5006:127.0.0.1:5006 steph@192.168.0.50 '
          since=$(date "+%F %T")
          sudo systemctl start actual-ai.service; rc=$?
          sudo journalctl -u actual-ai --since "$since" -o cat --no-pager | grep "^SUMMARY\|not reachable"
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

  # Actual Budget, at https://192.168.0.103:5006 on the home network and WireGuard.
  # The web app only loads over HTTPS or on localhost. Devices have to trust the
  # certificate first: see docs/actual.md.
  # Data is in /var/lib/private/actual (/var/lib/actual is a symlink to it).
  services.actual = {
    enable = true;
    package = unstable.actual-server;
    settings = {
      hostname = "0.0.0.0"; # IPv4 only: the module default "::" also takes public IPv6
      port = 5006;
      https = {
        key = "/run/credentials/actual.service/key";
        cert = "/run/credentials/actual.service/cert";
      };
    };
  };

  systemd.services.actual = {
    requires = [ "actual-cert.service" ];
    after = [ "actual-cert.service" ];
    serviceConfig.LoadCredential = [
      "key:${certDir}/server.key"
      "cert:${certDir}/server.crt"
    ];
  };

  # Only runs when there is no certificate yet. Its key never leaves the pi.
  systemd.services.actual-cert = {
    description = "Create the HTTPS certificate for Actual";
    unitConfig.ConditionPathExists = "!${certDir}/ca.crt";
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = "actual-cert";
      PrivateTmp = true;
      ExecStart = "${makeCert}/bin/actual-make-cert ${certDir}";
    };
  };

  # Home network and WireGuard only.
  networking.firewall.interfaces.end0.allowedTCPPorts = [ 5006 ];
  networking.firewall.interfaces.wg0.allowedTCPPorts = [ 5006 ];

  environment.systemPackages = [ actualCategorise ];

}
