# 0002: Run the Minecraft server with the itzg Docker image

- Status: accepted
- Date: 2026-12-13

## Context

My friends and I play a modded Minecraft pack (Cobbleverse on Fabric 1.21.1, plus about 30 extra mods). Until now the server ran on my main PC with AMP, and friends joined over Radmin VPN.

That setup worked, but it had two problems. The server took resources from the PC I work and play on, which is part of why I bought the mini PC. And everything was set up by hand: if I migrated or reset my PC, I had to redo all the settings and files manually, so I couldn't reproduce exactly what I had.

## Options

1. **AMP on the mini PC.** What I already know. A web panel with one click to start the server, see the logs and change settings. But it needs a paid licence, and its settings live in its own files and database, so rebuilding it is still mostly manual.
2. **The itzg/minecraft-server Docker image.** Free and open source, the most widely used Minecraft image. The whole server is one Compose file in git: modpack and version, Java version, memory, extra settings. It installs Cobbleverse from Modrinth by itself. No GUI: logs and commands go through the terminal.

## Decision

I chose itzg. The server can be rebuilt from this repo instead of set up by hand, and it is a better fit for learning DevOps and Docker. It also turned out much easier to launch than I expected.

It runs on its own VM (120). Friends join over Tailscale instead of Radmin: Tailscale was already set up on the mini PC, and sharing only this one VM means friends can reach the Minecraft server and nothing else in my lab, and I can remove a friend's access at any time.

## Consequences

- Easier: rebuilding or moving the server (`compose/minecraft/compose.yaml` plus a backup of `/srv/minecraft/data`), pinning versions so clients and server always match, and keeping a history of every change in git.
- Harder: no GUI. I miss opening a panel to see the logs and change settings. I now use the Proxmox console with `docker logs -f mc`, `docker exec mc rcon-cli` for commands, and edit settings in the Compose file or the mod config files.
- Revisit if: nothing for now. A friend needing to manage the server without a terminal, or wanting strangers to join, would be reasons to look again.
