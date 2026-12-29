# hosts

The nixos configuration are in the `/home/steph/nixos` on all hosts.

## pi 

`ssh stephs-pi`
`cd ~/nixos`
`git pull`
`sudo nixos-rebuild switch --flake .#pi`

## pc

`ssh stephs-pc`
`cd ~/nixos`
`git pull`
`sudo nixos-rebuild switch --flake .#pc`

## laptop

`ssh stephs-laptop`
`cd ~/nixos`
`git pull`
`sudo nixos-rebuild switch --flake .#laptop`

# docs

- `docs/claude-server.md`: the always-on Claude Code session on the pc and laptop (`claude-server@` service, `claude-attach`).
- `docs/actual.md`: Actual Budget on the pi, and on-demand AI categorisation on the pc (`actual-categorise`).
