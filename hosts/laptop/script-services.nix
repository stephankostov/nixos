{ config, lib, pkgs, repoRoot, ... }:
let
  thermalShutdownScript = pkgs.writeTextFile {
    name = "thermal-shutdown.py";
    executable = true;
    destination = "/bin/thermal-shutdown.py";
    text = builtins.readFile (repoRoot + "/scripts/thermal-shutdown.py");
  };
in
{

  systemd.services = {
    thermal-shutdown = {
      description = "Shutdown if temperatures stay too high";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${thermalShutdownScript}/bin/thermal-shutdown.py --max-c 95 --persist-sec 600";
        LoadCredential = "smpt_gmail_app_password:${config.sops.secrets.smpt_gmail_app_password.path}";
      };
      path = [ pkgs.lm_sensors pkgs.python3 pkgs.util-linux pkgs.coreutils ];
    };
    # `systemctl start claude-server@<project>` runs an interactive claude with Remote Control
    # in ~/workspace/<project>, continuing its latest conversation. It lives in a tmux server on
    # its own socket: `claude-attach <project>` to /resume a different one locally.
    # See docs/claude-server.md.
    "claude-server@" = {
      description = "Claude Code with Remote Control in ~/workspace/%i";
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      serviceConfig = {
        # tmux daemonises; when claude exits the session and server end, so systemd restarts it.
        Type = "forking";
        User = "steph";
        WorkingDirectory = "/home/steph/workspace/%i";
        Restart = "always";
        RestartSec = "10s";
        RuntimeDirectory = "claude-server/%i";
        ExecStart = "${pkgs.tmux}/bin/tmux -S /run/claude-server/%i/tmux new-session -d -s %i ${pkgs.claude-code}/bin/claude --continue --remote-control %H-%i --permission-mode bypassPermissions";
        # "-": after a crash the server is already gone.
        ExecStop = "-${pkgs.tmux}/bin/tmux -S /run/claude-server/%i/tmux kill-server";
      };
      # claude's tools get the same PATH as a login shell.
      path = [ "/run/wrappers" "/etc/profiles/per-user/steph" "/run/current-system/sw" ];
    };
  };

  systemd.targets.multi-user.wants = [ "claude-server@kla-ficl.service" ];

  systemd.timers = {
    thermal-shutdown = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "2min";
        OnUnitActiveSec = "60s";
        Unit = "thermal-shutdown.service";
      };
    };
  };

}
