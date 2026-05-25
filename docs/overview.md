# UniFi Overview

UniFi is the active network controller workspace for the lab's management-plane wireless and switching environment.

## Deployment Shape

- recommended path: Hyper-V guest running Debian or Ubuntu with Docker Compose
- alternate path: Windows host with Docker Desktop
- controller data and backups remain local to this folder layout

## Key Directories

- `../hyperv/`: recommended VM deployment assets
- `configuration.md`: supported settings and storage layout
- `operations.md`: operations, backup, restore, and troubleshooting
- `deployment-checklist.md`: deployment and restore verification
- `windows.md`: Windows-hosted alternate workflow

## Boundaries

- treat UniFi as management-plane infrastructure
- keep controller access limited to trusted admin paths
- do not let ad hoc troubleshooting notes accumulate outside `docs/archive/`
