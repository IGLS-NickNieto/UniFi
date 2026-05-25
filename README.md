# UniFi

Active UniFi controller deployment workspace with a preferred Hyper-V Linux guest path and a Windows-hosted fallback workflow.

## Documentation

- Overview: [`docs/overview.md`](docs/overview.md)
- Install guide: [`docs/install.md`](docs/install.md)
- Cross-reference: [`docs/cross-reference.md`](docs/cross-reference.md)
- Configuration: [`docs/configuration.md`](docs/configuration.md)
- Operations: [`docs/operations.md`](docs/operations.md)
- Deployment checklist: [`docs/deployment-checklist.md`](docs/deployment-checklist.md)
- Windows workflow: [`docs/windows.md`](docs/windows.md)

## Layout

- `hyperv/`: recommended VM deployment assets
- `docs/`: active operating and validation docs
- `docs/archive/`: historical troubleshooting and analysis
- `scripts/`: backup and helper scripts
- `backups/` and `data/`: controller state

## Notes

- Treat UniFi as management-plane infrastructure.
- Keep current procedures in `docs/` and push older troubleshooting material into `docs/archive/`.
