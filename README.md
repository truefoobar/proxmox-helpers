# 🚀 Proxmox Helper Scripts

Easy-to-use LXC container installers for Proxmox VE.

## Next.js LXC Container

Automatically creates a production-ready Next.js LXC container.

### 🚀 One-Line Installation

```bash
bash -c "$(wget -qLO - https://raw.githubusercontent.com/truefoobar/proxmox-helpers/main/ct/nextjs.sh)"
```

### ✨ Features

- ✅ Node.js 24 + pnpm
- ✅ Production-ready systemd service  
- ✅ Management commands included
- ✅ Beautiful demo application
- ✅ Automatic backups on deployment
- ✅ German timezone (Europe/Berlin)

### 📊 Default Configuration

- **CPU**: 2 cores
- **RAM**: 2048 MB  
- **Disk**: 8 GB
- **Network**: DHCP on vmbr0
- **Container**: Unprivileged
- **Port**: 3000

### 🛠️ Management Commands

After installation, use these commands inside the container:

- `nextjs-status` - Show application status
- `nextjs-deploy` - Deployment instructions  
- `nextjs-logs` - View live logs

### 📝 Deployment

1. SSH into container: `pct enter <container-id>`
2. Stop service: `systemctl stop nextjs`
3. Copy your production build to `/opt/nextjs/app/`
4. Fix permissions: `chown -R nextjs:nextjs /opt/nextjs/app`
5. Start service: `systemctl start nextjs`

### 🔧 Development

To deploy your own Next.js app:
1. Build your app with `next build` 
2. Copy the `.next/standalone` contents to `/opt/nextjs/app/`
3. Copy `.next/static` to `/opt/nextjs/app/.next/static/`
4. Restart the service

## 📄 License

MIT License - see LICENSE for details.

## 🙏 Acknowledgments

Inspired by [tteck's Proxmox Helper Scripts](https://tteck.github.io/Proxmox/).

---

**Author**: Marcel Dubiel  
**Repository**: https://github.com/truefoobar/proxmox-helpers
