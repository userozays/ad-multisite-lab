# Multi-site Active Directory Lab — Windows Server 2022

🇹🇷 [Türkçe](README.tr.md)

A realistic, fully scripted Active Directory environment for a fictional Turkish holding company — **one holding, two subsidiaries, three sites** — running on an Apple Silicon Mac with UTM.

Everything is reproducible from one config file: network, sites, OU tree, ~250 accounts, AGDLP groups, delegation, GPOs, branch RODC and a router that simulates real WAN latency between sites.

![Windows Server 2022](https://img.shields.io/badge/Windows_Server-2022-0078D6?logo=windows)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE?logo=powershell&logoColor=white)
![Alpine Linux](https://img.shields.io/badge/Alpine_Linux-3.25-0D597F?logo=alpinelinux&logoColor=white)
![UTM](https://img.shields.io/badge/UTM-QEMU-1E1E1E)

## Scenario

**Atlas Holding** (fictional) — domain `atlas.lab`

| Company | Sites | Departments |
|---|---|---|
| Atlas Holding (`HLD`) | Istanbul HQ | Management, IT, HR, Finance, Legal |
| Atlas Teknoloji (`TEK`) | Istanbul HQ, Izmir branch | Software, Sales, Marketing, Support, Field Service |
| Atlas Makina (`MAK`) | Kocaeli factory, Istanbul | Production, Quality, Maintenance, Logistics, Planning, OHS, Sales, Purchasing |

## Topology

```mermaid
flowchart TB
    NET((Internet))
    RTR["RTR01 · Alpine Linux<br/>router · NAT · WAN emulation"]
    NET --- RTR

    subgraph IST["Istanbul HQ · 192.168.10.0/24"]
        ISTDC["IST-DC01 .10<br/>Forest root DC · DNS · GC · FSMO"]
        ISTFS["IST-FS01 .20<br/>File server"]
    end
    subgraph KOC["Kocaeli factory · 192.168.20.0/24"]
        KOCDC["KOC-DC01 .10<br/>Additional DC · DNS · GC"]
    end
    subgraph IZM["Izmir branch · 192.168.30.0/24"]
        IZMDC["IZM-RODC01 .10<br/>Read-only DC"]
    end

    RTR ---|"~5 ms"| IST
    RTR ---|"~10 ms · 100 Mbit"| KOC
    RTR ---|"~15 ms · 50 Mbit · 0.1% loss"| IZM
```

AD site links: `IST–KOC` cost 100 / 15 min, `IST–IZM` cost 200 / 30 min.

## What it demonstrates

| Area | Implementation |
|---|---|
| **Site topology** | 3 AD sites, subnets and weighted site links; clients locate their local DC |
| **Branch security** | RODC in Izmir caches only Izmir users' passwords (Password Replication Policy) |
| **WAN realism** | `tc netem` on the router adds per-site latency, bandwidth caps and packet loss |
| **OU design** | Per-company / per-site OUs, Tier 0 admin OU, redirected default containers |
| **Identity data** | ~230 employees with Turkish names, titles, managers, extensions and per-company UPN suffixes — deterministic (seeded) and idempotent |
| **Access model** | AGDLP: `GG_` role groups → `DL_FS_` resource groups → NTFS permissions on access-based-enumeration shares |
| **Least privilege** | Separate `adm.*` admin accounts, 16-char fine-grained password policy for admins, helpdesk delegated *only* password reset / unlock via `dsacls` |
| **Policy** | Domain password & lockout policy, logon banner, screen lock, USB storage block on factory PCs, RDP on servers |
| **"Dirty" realism** | Service accounts with non-expiring passwords and an SPN, disabled leavers, shared factory terminals — useful for audit / security exercises |
| **Automation** | Unattended Windows install per VM (`autounattend.xml`), VM creation via UTM AppleScript, router installed headlessly over a serial console |

## Problems solved along the way

- **No Windows Server for ARM.** Server 2022 has no ARM64 build, so it runs under x86 emulation in UTM (QEMU TCG). VMs use BIOS + IDE + `e1000e` so Windows needs no extra drivers.
- **Hands-free installs.** A per-VM ISO carries `autounattend.xml` (disk layout, image, computer name, locale) and the lab scripts, which are copied to `C:\lab` at first logon. The only manual step is choosing the Administrator password — no secrets are stored in the repo.
- **Headless VMs showed a black window.** UTM creates scripted VMs without a display device; its AppleScript dictionary also has name clashes for `displays` / `serial ports`. Solved with raw four-char codes (`«class DiPs»`, `«class SrPt»`).
- **Router install without a GUI.** Alpine's `virt` kernel only talks to the serial console. [`tools/serial.py`](tools/serial.py) drives that console over TCP to run an unattended `setup-alpine` with an [answer file](router/alpine-answers).
- **Throttled 4.7 GB download.** Microsoft's CDN limits each connection to ~0.3 MB/s (≈5 h). [`tools/download-iso.sh`](tools/download-iso.sh) fetches 16 HTTP ranges in parallel: ~15 min.
- **PowerShell 5.1 and Turkish characters.** Scripts are saved as UTF-8 *with BOM*; case-insensitive hashtables broke `ş/Ş` transliteration, so it uses ordinal `String.Replace`; `.psd1` files cannot hold `[ordered]` dictionaries.
- **Emulated VMs crawling.** QEMU runs all x86 vCPUs on a single host thread by default on ARM hosts (`-accel tcg` without `thread=multi`). Enabling UTM's *Force Multicore* plus a lab-only tuning script ([`09-Lab-Performance.ps1`](scripts/09-Lab-Performance.ps1): remove Defender, stop Windows Update) are the fix.
- **Router-on-a-stick.** All sites share one L2 segment with separate subnets; ICMP redirects are disabled so inter-site traffic really goes through the router (and its latency).

## Repository layout

```
config/lab-config.psd1        single source of truth: domain, sites, IPs, companies, departments, headcount
scripts/00–08, 20             PowerShell build steps (network → forest → sites → OUs → users → groups → GPO → DCs → file server → join)
router/                       Alpine router setup + unattended install answers
utm/                          VM creation (AppleScript), per-VM ISO builder, autounattend template
tools/                        serial-console driver, parallel ISO downloader
docs/                         step-by-step UTM guide, real-world rollout approach (Turkish)
```

## Quick start

```bash
tools/download-iso.sh        # Windows Server 2022 Evaluation ISO
utm/build-isos.sh            # per-VM unattended-install ISOs
utm/create-vms.sh            # RTR01 + 4 Windows VMs in UTM
```

Then follow the build order in [README.tr.md](README.tr.md#kurulum-sırası) and the UTM guide in [docs/utm-kurulum.md](docs/utm-kurulum.md).

Host used: Apple M4, 24 GB RAM, UTM 5. Windows VMs: 4 GB (Desktop Experience) / 2 GB (Server Core).

## Status

| Component | State |
|---|---|
| Router, NAT, WAN emulation | ✅ Built and verified (persists across reboot) |
| VM provisioning + unattended Windows install | ✅ Verified on IST-DC01 |
| Lab network (static IPs, routing, internet) | ✅ Verified from IST-DC01 |
| Forest, sites, OUs, users, groups, GPOs (01–06) | 🔄 In progress |
| Additional DC, RODC, file server (07–08) | ⏳ Next |
| Windows 11 clients | ⏳ Planned |

## Real-world approach

How a project like this runs in an actual company — discovery, design, rollout and operations, mapped to each lab script: [docs/gercek-dunya-yaklasimi.md](docs/gercek-dunya-yaklasimi.md) (Turkish).

## License

MIT — see [LICENSE](LICENSE). All company names and people in this lab are fictional.
