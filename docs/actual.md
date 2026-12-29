# Actual Budget

Actual runs on the pi, on localhost only (`hosts/pi/actual.nix`). It is in the pi's nightly restic backup.

Open it from another device:

    ssh -N -L 5006:127.0.0.1:5006 stephs-pi

then go to http://localhost:5006.

## Categorising new transactions

After importing a CSV:

    ssh stephs-pi actual-categorise

This wakes the pc if it is off, runs the local model on its GPU over every transaction with no category, and turns the pc off again if it was off before. It never runs by itself (`hosts/pc/actual-ai.nix`).

- How the model chooses: `hosts/pc/actual-ai-prompt.hbs`. This repo is public, so keep personal details out of it.
- Transactions it was unsure of are tagged `#actual-ai-miss` and not retried until the tag is removed.
- Full log, on the pc: `journalctl -u actual-ai`.

## Updating

A flake update can move `actual-server`. The pinned `actual-ai` image in `hosts/pc/actual-ai.nix` has to bundle a matching `@actual-app/api`, so update both together, and switch both hosts.
