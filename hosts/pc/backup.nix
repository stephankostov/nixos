{ config, pkgs, ... }:

{
  environment.systemPackages = [ pkgs.restic ];

  # Same Nextcloud remote and credentials as hosts/pi/backup.nix, separate repository.
  services.restic.backups.pc = {
    initialize = true;
    repository = "rclone:nextcloud:restic-pc";
    passwordFile = config.sops.secrets.restic_password.path;
    paths = [
      # the real directory: restic would store /var/lib/actual as a bare symlink.
      "/var/lib/private/actual"
    ];

    # Daytime, as the pc is usually off overnight. Persistent catches up at the
    # next boot if it was off then too.
    timerConfig = {
      OnCalendar = "13:00";
      Persistent = true;
    };

    pruneOpts = [
      "--keep-daily 7"
      "--keep-weekly 4"
      "--keep-monthly 6"
    ];

    rcloneConfigFile = config.sops.secrets.rclone_conf.path;
  };
}
