# 0001: Use Proxmox VE as the hypervisor

- Status: accepted
- Date: 2026-12-12

## Context

This homelab is where I experiment with networking, containers, deployments, backups and other DevOps work, so I build skills I can use and show on my resume, and run things I actually use.

I want to run monitoring, game servers, and everyday apps such as photos and movies. Because I'm learning, I will break things, so it must be cheap to undo mistakes and rebuild. I want to learn tools companies actually use, and everything has to be free.

Right now the lab is one mini PC (i5-10500T, 32 GB RAM, 512 GB NVMe), so the hardware is the limit. Long term I can see the setup growing to more machines.

## Options

1. **Proxmox VE.** Free and open source, with VMs and LXC containers, snapshots, built-in backups, templates and a good web UI. It has a huge community, so it is the easiest to start with and to get help for, and it can cluster more machines later.
2. **Plain Ubuntu with Docker, no hypervisor.** The simplest and lightest. But I'm experimenting, and here one mistake on the host can break everything, with no whole-machine snapshots and no separate VMs for things like Kubernetes nodes.
3. **VMware ESXi.** The big name in company datacenters, but its free version was cut back after Broadcom bought VMware, and licensing keeps changing. That makes it a risky base for a lab meant to last years.
4. **XCP-ng.** Free and capable, but the opposite of Proxmox for community and support: fewer guides and less help when I get stuck.

## Decision

I chose Proxmox VE (9.3). It is free, widely used, simple to work with, and has the features I need to experiment safely: snapshots, backups, templates and both VMs and containers.

## Consequences

What I tried on day one and liked: the UI is simple and capable. I cloned a ready VM from a template in under a minute, rolled back a broken VM with a snapshot, and deleted a VM then restored it from a backup.

What is harder:
- The web UI uses a self-signed certificate. Desktop browsers warn but let me continue; my phone refused with no way past it. I worked around it with Tailscale Serve, which gives a trusted certificate.
- Email alerts did not work out of the box (Gmail rejects mail sent directly from a home IP) and needed a Gmail SMTP setup. Not a big deal now, but it will matter once I run important things.
- The free version shows a "No valid subscription" pop-up at every login, and needs a manual switch to the free update repo.
- Proxmox skills carry over less directly to cloud jobs than Kubernetes or AWS do. Those come later in the roadmap.

When I would revisit this: not yet. I'm new, so I want to learn one platform well first. If my use case later fits another platform better, for example the lab grows to several machines with needs Proxmox doesn't meet, or Proxmox changes its free version, I will write a new decision record.
