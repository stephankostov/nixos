{ config, lib, pkgs, repoRoot, ... }:
let
  # Called over ssh by Home Assistant's sensor.stephs_pc_gpu; see
  # configuration.yaml in the home-assistant repo. Glances below cannot do the
  # GPU: its upstream unit sets PrivateDevices, so /dev/nvidia* is invisible to
  # it even with glances' nvidia-ml-py extra installed.
  gpuStatsScript = pkgs.writeTextFile {
    name = "gpu-stats";
    executable = true;
    destination = "/bin/gpu-stats";
    text = builtins.readFile (repoRoot + "/scripts/gpu-stats.sh");
  };
in
{

  environment.systemPackages = [ gpuStatsScript ];

  # Glances' REST API on :61208, polled by Home Assistant's Glances integration
  # for cpu / load / memory / swap / filesystems / disk io / network / lm_sensors
  # temperatures. `--webserver` is the module's default extraArgs, which is what
  # serves /api/4 as well as the web UI.
  services.glances.enable = true;

  # That API is unauthenticated, so rather than services.glances.openFirewall
  # (which would open 61208 on every interface, eduroam included) it is reachable
  # on the home ethernet link only.
  networking.firewall.interfaces.enp4s0.allowedTCPPorts = [ 61208 ];

}
