# Next.js LXC Container Documentation

## Overview

This script creates a production-ready Next.js LXC container in Proxmox VE.

## Installation

```bash
bash -c "$(wget -qLO - https://raw.githubusercontent.com/YOUR_USERNAME/YOUR_REPO/main/ct/nextjs.sh)"
```

## Configuration

The container is configured with:
- Debian 12 base
- Node.js 24
- pnpm package manager
- systemd service
- Unprivileged container for security

## File Structure

```
/opt/nextjs/
├── app/           # Application files
├── backups/       # Automatic backups
└── logs/          # Application logs
```

## Management

Use the included management commands for easy operation.
