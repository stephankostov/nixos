# Actual Budget

Actual runs on the pi (`hosts/pi/actual.nix`), at https://192.168.0.103:5006 on the home network and over WireGuard. It is in the pi's nightly restic backup.

## Trusting the certificate

Each device has to trust the pi's own certificate once. Copy it to the Mac:

    scp stephs-pi:/var/lib/actual-cert/ca.crt ~/Downloads/actual-pi.crt

- Mac: `sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain ~/Downloads/actual-pi.crt`, then restart the browser.
- iPhone: AirDrop the file to it, install it in Settings > General > VPN & Device Management, then turn it on in Settings > General > About > Certificate Trust Settings.

It lasts 820 days. To renew it, on the pi: `sudo rm /var/lib/actual-cert/ca.crt && sudo systemctl restart actual-cert actual`, then trust the new one on each device. See when it expires:

    ssh stephs-pi 'nix run nixpkgs#openssl -- x509 -enddate -noout -in /var/lib/actual-cert/ca.crt'

## Categorising new transactions

After importing a CSV:

    ssh stephs-pi actual-categorise

This wakes the pc if it is off, runs the local model on its GPU over every transaction with no category, and turns the pc off again if it was off before. It never runs by itself (`hosts/pc/actual-ai.nix`).

- How the model chooses: `hosts/pc/actual-ai-prompt.hbs`. This repo is public, so keep personal details out of it.
- Transactions it was unsure of are tagged `#actual-ai-miss` and not retried until the tag is removed.
- Full log, on the pc: `journalctl -u actual-ai`.

## Updating

A flake update can move `actual-server`. The pinned `actual-ai` image in `hosts/pc/actual-ai.nix` has to bundle a matching `@actual-app/api`, so update both together, and switch both hosts.
