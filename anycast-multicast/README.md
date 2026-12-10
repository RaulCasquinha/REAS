# Anycast & Multicast Lab — Ubuntu Guide

Three Containerlab/Arista-cEOS topologies, each building on the last: OSPF anycast → PIM-SM
multicast within one domain → two PIM-SM domains joined by MSDP and Anycast RP. Brief:
[`../docs/work2/anycast_multicast_instructions.md`](../docs/work2/anycast_multicast_instructions.md).
Report: [`../docs/report2/`](../docs/report2/README.md).

```mermaid
flowchart TD
    subgraph S1["01-anycast/ — OSPF Anycast"]
        A1["r1/r2 + dns1/dns2<br/>shared anycast loopback"]
    end

    subgraph S2["02-multicast-intra/ — PIM-SM, one domain"]
        B1["r1/r2/r3 (RP)<br/>source -> receiver"]
    end

    subgraph S3["03-multicast-inter/ — PIM-SM, two domains"]
        C1["Domain 1 (AS65001, 2 routers) + Domain 2 (AS65002, 2 routers)<br/>MSDP + eBGP + Anycast RP"]
    end

    S1 -.OSPF/Containerlab concepts carry forward.-> S2
    S2 -->|topology extended with a 2nd domain| S3

    R["../docs/report2/ — written report"]
    S1 --> R
    S2 --> R
    S3 --> R
```

## Prerequisites

- Docker.
- [Containerlab](https://containerlab.dev) — `bash -c "$(wget -qO - https://get.containerlab.dev)"`,
  or `nix-shell` (see `README-nixos.md`) if you're on NixOS.
- The Arista **cEOS64-lab** image. This is registration-gated (Arista account) or distributed
  via Moodle for this course — **you must download it yourself**, then:

  ```bash
  docker import anycast-multicast/images/cEOS64-lab-<version>.tar.xz ceos:<version>
  docker tag ceos:<version> ceos:latest
  ```

  Place the downloaded `.tar.xz` at `anycast-multicast/images/` (gitignored — never commit it).

### Measured resource footprint (this host)

A single standalone `ceos:latest` container takes ~20s to reach a responsive `Cli` prompt and
settles at **~1.9 GB RAM**. Budget accordingly: stage 1 (4 cEOS) and stage 2 (3 cEOS) fit
comfortably on a 16 GB machine; stage 3 was trimmed from 6 to 4 cEOS nodes for the same reason
(see `03-multicast-inter/multicast-inter.clab.yml`'s header comment). `containerlab deploy`
needs root — see `modules/security/containerlab-sudo.nix` in this user's NixOS config for how
that's granted without a password prompt on every invocation; on plain Ubuntu, `sudo
containerlab ...` directly.

## Repository layout

| Folder | Stage | Status |
|---|---|---|
| [`01-anycast/`](01-anycast/README.md) | OSPF Anycast | Not yet executed |
| [`02-multicast-intra/`](02-multicast-intra/README.md) | IP Multicast Intra-Domain (PIM-SM) | Not yet executed |
| [`03-multicast-inter/`](03-multicast-inter/README.md) | IP Multicast Inter-Domain (MSDP + Anycast RP, trimmed to 4 routers) | Not yet executed |

## Quick start

```bash
cd anycast-multicast
./apply-config.sh   # pick a stage: 01-anycast / 02-multicast-intra / 03-multicast-inter
```

This destroys whatever topology is currently active, copies the chosen stage into `active/`,
and runs `containerlab deploy`. Use `./cluster.sh {start|kill|status}` afterwards to
restart/stop/inspect without switching stages. Each stage's own `README.md` has the exact
Arista CLI commands to push and verify its configuration.

## Cleanup

```bash
./cluster.sh kill
```
