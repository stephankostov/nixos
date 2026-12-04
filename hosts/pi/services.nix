{ config, lib, pkgs, ... }:
{

    virtualisation = {
        docker.enable = true;
        oci-containers = {
        backend = "docker";
        containers.home-assistant = {
            image = "ghcr.io/home-assistant/home-assistant:stable";
            autoStart = true;

            volumes = [
            "/var/lib/hass:/config"
            "/etc/localtime:/etc/localtime:ro"
            "/run/dbus:/run/dbus:ro"
            # Private key for `ssh steph@stephs-pc`, used by Home Assistant's PC
            # power switch (shell_command.stephs_pc_shutdown in configuration.yaml).
            # /run/secrets is a symlink into the current /run/secrets.d generation;
            # docker resolves it at container start and the bind mount pins that
            # inode, so the generation bump on each nixos-rebuild does not break it.
            # Restart the container if the key value itself ever changes.
            "/run/secrets/ssh_pi_to_pc:/run/ha-secrets/stephs_pc:ro"
            ];

            extraOptions = [
            "--privileged"
            "--network=host"
            "--device=/dev/serial/by-id/usb-ITead_Sonoff_Zigbee_3.0_USB_Dongle_Plus_e2926cd33827ee11bee58fc1f49e3369-if00-port0:/dev/ttyUSB0"
            ];

            environment = {
            TZ = "Europe/London";
            };
        };
        };
    };

    # Home Assistant runs as root in Docker, so its files are root-owned.
    # Give the hass group read/write on existing files, and a default ACL so
    # files HA creates later are group-writable too.
    systemd.tmpfiles.rules = [
        "A+ /var/lib/hass - - - - group:hass:rwX,default:group:hass:rwX"
        # HA (root in the container) writes stephs-pc's ssh host key here the
        # first time the PC power switch is turned off. Gitignored.
        "d /var/lib/hass/.ssh 0750 root hass -"
    ];

    # /var/lib/hass is a git repo owned by root; let steph use git in it.
    programs.git = {
        enable = true;
        config.safe.directory = "/var/lib/hass";
    };

    services.plex = {
        enable = false;
        openFirewall = true;
        user = "plex";
        group = "media";
        dataDir = "/var/lib/plex";
    };

    services.jellyfin = {
        enable = true;
        openFirewall = true;   # opens TCP 8096/8920 and UDP 1900/7359
        group = "media";       # same group as Plex, so it can read your library
        dataDir = "/var/lib/jellyfin";  # where to store metadata and config
    };

    services.audiobookshelf = {
        enable = true;
        openFirewall = true;
        host = "0.0.0.0";      # bind all interfaces; default 127.0.0.1 is Pi-local only
        port = 8041;           # 8040 is qBittorrent's web UI
        group = "media";       # read access to /mnt/storage/media/books
    };

    services.syncthing = {
        enable = true;
        user = "syncthing";
        group = "syncthing";
        dataDir = "/var/lib/syncthing";
        configDir = "/var/lib/syncthing/.config/syncthing";
        openDefaultPorts = true;
        guiAddress = "0.0.0.0:8384";
    };

    services.qbittorrent = {
        enable = true;
        openFirewall = true;
        torrentingPort = 64701;
        webuiPort = 8040;
        user = "qbittorrent"; 
        group = "media";
        profileDir = "/var/lib/qbittorrent";  
    };
}