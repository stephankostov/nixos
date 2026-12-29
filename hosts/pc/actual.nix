{ config, lib, pkgs, ... }:
let
  enableAi = true;
  dryRun = false; # true only logs suggestions, without touching the budget
  model = "gemma3:27b"; # llama3.1:8b was much worse at recognising local shops
in
{

  # Actual Budget. Bound to localhost; reach it from another device over an ssh tunnel:
  #   ssh -N -L 5006:127.0.0.1:5006 stephs-pc   then http://localhost:5006
  # The web app only loads over HTTPS or on localhost, so opening the port on the
  # LAN would not work. An open tunnel is a login session, so idle-shutdown.py will
  # not power the pc off while one is up.
  # Data is in /var/lib/private/actual (/var/lib/actual is a symlink to it).
  services.actual = {
    enable = true;
    settings = {
      hostname = "127.0.0.1"; # module default is "::"
      port = 5006;
    };
  };

  # Categorises transactions locally so none of them leave this machine. The model
  # is loaded on request and dropped after 5 idle minutes, which matters here:
  # idle-shutdown.py counts more than 500 MiB of GPU memory in use as busy.
  services.ollama = lib.mkIf enableAi {
    enable = true;
    package = pkgs.ollama-cuda;
    loadModels = [ model ];
    environmentVariables = {
      OLLAMA_NO_CLOUD = "1";
      # the prompts are short, and this keeps the model entirely on the GPU.
      OLLAMA_CONTEXT_LENGTH = "8192";
    };
  };

  # ACTUAL_PASSWORD and ACTUAL_BUDGET_ID, as an env file. Declared here rather than
  # in secrets.nix because sops-nix fails the build if the key doesn't exist yet.
  sops.secrets = lib.mkIf enableAi {
    actual_ai_env = { owner = "root"; group = "root"; mode = "0400"; };
  };

  systemd.services.docker-actual-ai = lib.mkIf enableAi {
    wants = [ "actual.service" "ollama.service" ];
    after = [ "actual.service" "ollama.service" "ollama-model-loader.service" ];
  };

  virtualisation = lib.mkIf enableAi {
    docker.enable = true;
    oci-containers = {
      backend = "docker"; # same as the pi
      containers.actual-ai = {
        # 3.0.3 bundles Actual API 26.10.0, matching services.actual (26.10.0). It can
        # break if the two drift too far apart, so when a flake update moves
        # actual-server, bump this to a release with the matching @actual-app/api.
        image = "docker.io/sakowicz/actual-ai:3.0.3@sha256:e7abc79aaa163078d60da0cfb6c84ac51f1218dc400955ab4fa36441586fb964";
        extraOptions = [ "--network=host" ]; # to reach both services on localhost
        environmentFiles = [ config.sops.secrets.actual_ai_env.path ];
        environment = {
          ACTUAL_SERVER_URL = "http://127.0.0.1:5006";
          LLM_PROVIDER = "ollama";
          OLLAMA_BASE_URL = "http://127.0.0.1:11434/api";
          OLLAMA_MODEL = model;
          LLM_TIMEOUT_MS = "600000";
          CLASSIFICATION_SCHEDULE_CRON = "0 */4 * * *";
          TZ = config.time.timeZone;
          FEATURES = builtins.toJSON (
            # the limiter is meant for cloud APIs; the model runs on this machine.
            [ "classifyOnStartup" "disableRateLimiter" ] ++ lib.optional dryRun "dryRun"
          );
          # Instructions to the model; edit that file to change how it chooses. It
          # can only pick from categories that already exist in Actual.
          PROMPT_TEMPLATE = builtins.readFile ./actual-ai-prompt.hbs;
          GUESSED_TAG = "#actual-ai";
          NOT_GUESSED_TAG = "#actual-ai-miss";
        };
      };
    };
  };

}
