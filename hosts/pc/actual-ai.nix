{ config, lib, pkgs, ... }:
let
  dryRun = false; # true only logs suggestions, without touching the budget
  model = "gemma3:27b"; # llama3.1:8b was much worse at recognising local shops

  # Bundles Actual API 26.10.0, matching the server in hosts/pi/actual.nix (26.10.0).
  # It can break if the two drift too far apart, so when a flake update moves
  # actual-server, bump this to a release with the matching @actual-app/api.
  image = "docker.io/sakowicz/actual-ai:3.0.3@sha256:e7abc79aaa163078d60da0cfb6c84ac51f1218dc400955ab4fa36441586fb964";
in
{

  # Categorises Actual Budget transactions with a local LLM, so none of them go to a
  # cloud service. Actual itself runs on the pi. Nothing here starts on its own: run
  # `actual-categorise` on the pi, which tunnels its Actual to port 5006 here and
  # starts actual-ai.service. See docs/actual.md.
  services.ollama = {
    enable = true;
    package = pkgs.ollama-cuda;
    environmentVariables = {
      OLLAMA_NO_CLOUD = "1";
      # the prompts are short, and this keeps the model entirely on the GPU.
      OLLAMA_CONTEXT_LENGTH = "8192";
    };
  };

  # Only up while actual-ai needs it, which also frees the GPU straight afterwards.
  systemd.services.ollama = {
    wantedBy = lib.mkForce [ ];
    unitConfig.StopWhenUnneeded = true;
  };

  virtualisation.docker.enable = true;

  # ACTUAL_PASSWORD and ACTUAL_BUDGET_ID, as an env file.
  sops.secrets.actual_ai_env = { owner = "root"; group = "root"; mode = "0400"; };

  systemd.services.actual-ai = {
    description = "Categorise new Actual Budget transactions once";
    requires = [ "ollama.service" "docker.service" ];
    after = [ "ollama.service" "docker.service" ];
    path = [ config.services.ollama.package config.virtualisation.docker.package pkgs.curl ];

    environment = {
      HOME = "/root"; # the ollama command refuses to run without it
      ACTUAL_SERVER_URL = "https://127.0.0.1:5006";
      # put there by actual-categorise.
      NODE_EXTRA_CA_CERTS = "/run/actual-ca.crt";
      LLM_PROVIDER = "ollama";
      OLLAMA_BASE_URL = "http://127.0.0.1:11434/api";
      OLLAMA_MODEL = model;
      LLM_TIMEOUT_MS = "600000";
      TZ = config.time.timeZone;
      # With no CLASSIFICATION_SCHEDULE_CRON it classifies once and exits. The
      # limiter is meant for cloud APIs; the model runs on this machine.
      FEATURES = builtins.toJSON (
        [ "classifyOnStartup" "disableRateLimiter" ] ++ lib.optional dryRun "dryRun"
      );
      # Instructions to the model; edit that file to change how it chooses. It can
      # only pick from categories that already exist in Actual.
      PROMPT_TEMPLATE = builtins.readFile ./actual-ai-prompt.hbs;
      GUESSED_TAG = "#actual-ai";
      NOT_GUESSED_TAG = "#actual-ai-miss";
    };

    serviceConfig = {
      Type = "oneshot"; # so `systemctl start` waits for it to finish
      TimeoutStartSec = "6h";
      RuntimeDirectory = "actual-ai";
      ExecStopPost = "-${config.virtualisation.docker.package}/bin/docker rm -f actual-ai";
    };

    script = ''
      set -o pipefail
      curl -fsS -o /dev/null --max-time 10 --cacert "$NODE_EXTRA_CA_CERTS" "$ACTUAL_SERVER_URL" || {
        echo "Actual is not reachable on port 5006; run actual-categorise on the pi instead"
        exit 1
      }
      for _ in $(seq 30); do ollama list >/dev/null 2>&1 && break; sleep 1; done
      ollama show ${model} >/dev/null 2>&1 || ollama pull ${model}

      # host networking, to reach both servers on localhost.
      docker run --rm --name actual-ai --network=host --log-driver=none \
        --env-file ${config.sops.secrets.actual_ai_env.path} \
        -v "$NODE_EXTRA_CA_CERTS:$NODE_EXTRA_CA_CERTS:ro" -e NODE_EXTRA_CA_CERTS \
        -e ACTUAL_SERVER_URL -e LLM_PROVIDER -e OLLAMA_BASE_URL -e OLLAMA_MODEL \
        -e LLM_TIMEOUT_MS -e TZ -e FEATURES -e PROMPT_TEMPLATE -e GUESSED_TAG \
        -e NOT_GUESSED_TAG \
        ${image} 2>&1 | tee "$RUNTIME_DIRECTORY/log"

      # it exits 0 even when it failed, so go by the log.
      count() { grep -ci "$1" "$RUNTIME_DIRECTORY/log" || true; }
      errors=$(count error)
      echo "SUMMARY: $(count 'processing transaction') transactions processed, $errors errors"
      [ "$errors" = 0 ]
    '';
  };

}
