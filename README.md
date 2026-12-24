# homelab

My homelab, built like production infrastructure: everything in this repo, reproducible from git, and documented. The end goal is to wipe the hardware and rebuild the whole lab from this repo and off-site backups.

## Hardware

| Part | Spec |
| --- | --- |
| Host | Lenovo ThinkCentre M80q Gen 1 (used, business mini PC) |
| CPU | Intel Core i5-10500T, 6 cores / 12 threads, 35 W |
| RAM | 32 GB DDR4 (2 x 16 GB, dual channel) |
| Storage | 512 GB NVMe (system + VMs) |
| GPU | Intel UHD 630 (Quick Sync for media transcoding) |
| Network | Intel I219-LM 1 GbE |

Validation results (memory test, SMART, thermals, firmware): [docs/hardware.md](docs/hardware.md).

## Candidate stack

Nothing here is final yet. Each choice gets a decision record once I've made it.

| Layer | Candidate | Status |
| --- | --- | --- |
| Hypervisor | Proxmox VE 9.3 | Chosen, see [ADR 0001](docs/decisions/0001-hypervisor.md) |
| Remote access | Tailscale (home connection is behind CGNAT) | Candidate |
| Apps | Docker Compose | Candidate |
| Reverse proxy / TLS | Caddy with DNS-01 certificates | Candidate |
| Monitoring | Prometheus, Grafana, Loki, Alloy, Alertmanager | Candidate |
| Provisioning | Terraform (bpg/proxmox) + Ansible | Candidate |
| Secrets | SOPS + age | Candidate |
| Off-site backup | restic to AWS S3 | Candidate |
| Orchestration | k3s + Argo CD | Candidate |

## Roadmap

- [x] Part 0: Validate hardware, open this repo
- [x] Part 1: Hypervisor foundations (template VMs, Tailscale, backups, restore test)
- [ ] Part 2: First services (Jellyfin with Quick Sync, Minecraft, dashboard, Caddy)
- [ ] Part 3: Monitoring and phone alerts
- [ ] Part 4: Infrastructure as code (Terraform, Ansible, SOPS)
- [ ] Part 5: AWS hybrid (S3 backups, Route 53, cost controls)
- [ ] Part 6: Kubernetes and GitOps (k3s, Argo CD)
- [ ] Part 7: Daily services, then Vaultwarden behind a security gate
- [ ] Part 8: Capstone: wipe and rebuild everything from this repo

## Repo layout

```
docs/
  hardware.md        hardware specs and validation results
  decisions/         architecture decision records (ADRs)
  runbooks/          step-by-step procedures (restore, rebuild)
  incidents/         write-ups of things that broke
scripts/             one-off helper scripts
```

Later parts add `ansible/`, `terraform/`, `compose/` and `cluster/`.

## Rules

- No secrets in git, ever. See [SECURITY.md](SECURITY.md).
- Every real choice gets a decision record in `docs/decisions/`.
- Every outage, however small, gets a write-up in `docs/incidents/`.
