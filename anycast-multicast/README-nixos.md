# Anycast & Multicast Lab — NixOS Guide

`shell.nix` (`nix-shell`) gets you `containerlab` for a one-off session. On this project's
actual dev machine, `containerlab` is instead installed persistently via home-manager
(`home/raulc.nix`'s `home.packages`), so it's just on `$PATH` already — no `nix-shell` needed.

`containerlab deploy`/`destroy` need root (it manipulates network namespaces). A NOPASSWD sudo
rule scoped to just the `containerlab` binary is configured declaratively in
`modules/security/containerlab-sudo.nix` (imported from `hosts/nixosDesktop/configuration.nix`)
— after `sudo nixos-rebuild switch`, `sudo containerlab ...` works without a password prompt on
every single invocation (important since this gets run repeatedly while iterating). **sudo
matches the literal resolved binary path**, so invoke it as the exact path the rule was built
against if a plain `sudo containerlab` ever reports "a password is required" (e.g. after a
nixpkgs update changes the store path) — `readlink -f $(which containerlab)` gives the current
one; `run-lab.sh` reads it from a `CLAB` env var (default: plain `containerlab`, which is what
plain Ubuntu needs) so you can `export CLAB=$(readlink -f $(which containerlab))` once per
shell instead of hardcoding it.

## Prerequisites

- Docker daemon running on the host (via `virtualisation.docker.enable = true;` + `nixos-rebuild switch`).
- The Arista cEOS64-lab image, imported into Docker as `ceos:latest` — see "Importing the cEOS
  image" below. **This step is manual and cannot be scripted**: the image is gated behind an
  Arista account registration (or distributed via Moodle for this course).

## Importing the cEOS image

1. Register at https://www.arista.com/en/support/software-download and download
   `cEOS64-lab-<version>.tar.xz` for 64-bit (or get it from Moodle), and place it at
   `anycast-multicast/images/cEOS64-lab-<version>.tar.xz` (gitignored — never commit it).
2. Import and tag it:

   ```bash
   docker import anycast-multicast/images/cEOS64-lab-<version>.tar.xz ceos:<version>
   docker tag ceos:<version> ceos:latest
   ```

## 1. Stages available

| Folder | Stage | What it is |
|---|---|---|
| `01-anycast/` | Anycast | OSPF anycast service — 2 routers, 2 DNS servers sharing one loopback, 1 client |
| `02-multicast-intra/` | IP Multicast Intra-Domain | PIM-SM in one domain — 3 routers, 1 source, 1 receiver, Anycast RP |
| `03-multicast-inter/` | IP Multicast Inter-Domain | Two PIM-SM domains joined via MSDP + Anycast RP |

```bash
./apply-config.sh
```

Pick a stage by number; it destroys whatever Containerlab topology is active, copies the chosen
stage's files into `active/`, and runs `containerlab deploy`.

## 2. Pushing device configuration

Each stage's `README.md` documents the Arista EOS CLI commands to push (from `configs/`) and the
`show` commands used to verify them. Reach a node's CLI with:

```bash
docker exec -it clab-<topology-name>-<node> Cli
```

## Cleanup

```bash
./cluster.sh kill
```
