#!/usr/bin/env bash

# Copyright (c) 2025 truefoobar
# License: MIT
# Source: https://github.com/truefoobar/proxmox-helpers

set -euo pipefail

# Colors
RD='\033[01;31m'
YW='\033[33m'
GN='\033[1;92m'
BL='\033[36m'
BFR='\r\033[K'
HOLD='\033[1;90m-\033[0m\033[1;37m-\033[0m\033[1;90m'
CM="${GN}✓\033[m"
CROSS="${RD}✗\033[m"
CL='\033[m'
DGN='\033[32m'
BGN='\033[4;92m'

function header_info {
clear
cat <<"EOF"
 ____                                    
|  _ \ _ __ _____  ___ __ ___   _____  __
| |_) | '__/ _ \ \/ / '_ ` _ \ / _ \ \/ /
|  __/| | | (_) >  <| | | | | | (_) >  <
|_|   |_|  \___/_/\_\_| |_| |_|\___/_/\_\
    Next.js LXC Container Installer
EOF
}

function msg_info() {
    local msg="$1"
    echo -ne " ${HOLD} ${BL}${msg}..."
}

function msg_ok() {
    local msg="$1"
    echo -e "${BFR} ${CM} ${GN}${msg}${CL}"
}

function msg_error() {
    local msg="$1"
    echo -e "${BFR} ${CROSS} ${RD}${msg}${CL}"
    exit 1
}

# Check if we're on Proxmox
if ! command -v pct >/dev/null 2>&1; then
    msg_error "This script must be run on a Proxmox VE host"
fi

# App configuration
APP="Next.js"
var_disk="8"
var_cpu="2"
var_ram="2048"
NSAPP="nextjs"
var_unprivileged="1"

header_info
echo -e "Loading..."

# Get next VM ID
NEXTID=$(pvesh get /cluster/nextid 2>/dev/null || echo "100")
CTID=$NEXTID

function default_settings() {
    echo -e "${DGN}Using Container Type: ${BGN}Unprivileged${CL}"
    echo -e "${DGN}Using Root Password: ${BGN}Automatic Login${CL}"
    echo -e "${DGN}Using Container ID: ${BGN}$NEXTID${CL}"
    echo -e "${DGN}Using Hostname: ${BGN}$NSAPP${CL}"
    echo -e "${DGN}Using Disk Size: ${BGN}$var_disk GB${CL}"
    echo -e "${DGN}Allocated Cores: ${BGN}$var_cpu${CL}"
    echo -e "${DGN}Allocated RAM: ${BGN}$var_ram MB${CL}"
    echo -e "${DGN}Using Bridge: ${BGN}vmbr0${CL}"
    echo -e "${DGN}Using Static IP: ${BGN}dhcp${CL}"
    echo -e "${BL}Creating a $APP LXC using the above default settings${CL}"
}

# Find available template
function find_template() {
    # Check for available Debian templates
    local templates=(
        "debian-12-standard_12.2-1_amd64.tar.zst"
        "debian-12-standard_12.7-1_amd64.tar.zst"
        "debian-11-standard_11.7-1_amd64.tar.zst"
    )
    
    for template in "${templates[@]}"; do
        if pveam list local | grep -q "$template"; then
            echo "$template"
            return 0
        fi
    done
    
    # If no template found, download latest Debian 12
    msg_info "Downloading Debian 12 template"
    pveam update >/dev/null 2>&1
    pveam download local $(pveam available | grep debian-12-standard | tail -1 | awk '{print $2}') >/dev/null 2>&1
    pveam list local | grep debian-12-standard | tail -1 | awk '{print $2}'
}

default_settings

# Get template
TEMPLATE=$(find_template)
if [ -z "$TEMPLATE" ]; then
    msg_error "Could not find or download a suitable template"
fi

# Create LXC Container
msg_info "Creating LXC Container"

# Determine storage
STORAGE="local-lvm"
if ! pvesm status | grep -q "local-lvm"; then
    STORAGE="local"
fi

pct create $CTID local:vztmpl/$TEMPLATE \
  --arch amd64 \
  --cores $var_cpu \
  --hostname $NSAPP \
  --memory $var_ram \
  --net0 name=eth0,bridge=vmbr0,type=veth,ip=dhcp \
  --ostype debian \
  --rootfs $STORAGE:$var_disk \
  --swap 512 \
  --unprivileged $var_unprivileged \
  --features nesting=1 \
  --startup order=3 \
  --password="" \
  --ssh-public-keys /dev/null >/dev/null 2>&1 || {
    msg_error "Failed to create container"
}

msg_ok "Created LXC Container"

# Wait a moment
sleep 2

# Start container
msg_info "Starting LXC Container"
pct start $CTID >/dev/null 2>&1 || {
    msg_error "Failed to start container"
}

# Wait for container to be ready
sleep 5

# Check if container is running
if ! pct status $CTID | grep -q "running"; then
    msg_error "Container is not running"
fi

msg_ok "Started LXC Container"

# Install Next.js
msg_info "Installing Next.js Application"

# Create installation script
cat > /tmp/nextjs-install-$CTID.sh << 'EOF'
#!/bin/bash
set -euo pipefail

# Update system
apt-get update && apt-get upgrade -y

# Install dependencies
apt-get install -y curl wget gnupg2 software-properties-common apt-transport-https ca-certificates

# Install Node.js 24
curl -fsSL https://deb.nodesource.com/setup_24.x | bash -
apt-get install -y nodejs

# Install pnpm
npm install -g pnpm

# Create nextjs user
adduser --system --group --home /opt/nextjs --shell /bin/bash nextjs
mkdir -p /opt/nextjs/app /opt/nextjs/backups
chown -R nextjs:nextjs /opt/nextjs

# Set timezone
timedatectl set-timezone Europe/Berlin

# Create Next.js application
cat > /opt/nextjs/app/package.json << 'PKGJSON'
{
  "name": "nextjs-lxc-app",
  "version": "1.0.0",
  "private": true,
  "scripts": {
    "build": "next build",
    "start": "next start -p 3000"
  },
  "dependencies": {
    "next": "^14.0.0",
    "react": "^18.0.0",
    "react-dom": "^18.0.0"
  }
}
PKGJSON

mkdir -p /opt/nextjs/app/pages

cat > /opt/nextjs/app/pages/index.js << 'INDEXJS'
import { useState, useEffect } from 'react'

export default function Home() {
  const [time, setTime] = useState(new Date())
  const [mounted, setMounted] = useState(false)

  useEffect(() => {
    setMounted(true)
    const timer = setInterval(() => setTime(new Date()), 1000)
    return () => clearInterval(timer)
  }, [])

  if (!mounted) return null

  return (
    <div style={{
      minHeight: '100vh',
      background: 'linear-gradient(135deg, #667eea 0%, #764ba2 100%)',
      color: 'white',
      display: 'flex',
      flexDirection: 'column',
      alignItems: 'center',
      justifyContent: 'center',
      fontFamily: 'system-ui, -apple-system, sans-serif',
      padding: '2rem'
    }}>
      <div style={{ textAlign: 'center', maxWidth: '600px' }}>
        <h1 style={{ fontSize: '3rem', marginBottom: '1rem', textShadow: '2px 2px 4px rgba(0,0,0,0.3)' }}>
          🚀 Next.js LXC
        </h1>
        <p style={{ fontSize: '1.2rem', marginBottom: '2rem', opacity: 0.9 }}>
          Your Next.js application is running successfully in Proxmox LXC!
        </p>
        <div style={{
          background: 'rgba(255,255,255,0.1)',
          borderRadius: '15px',
          padding: '1.5rem',
          marginBottom: '2rem',
          backdropFilter: 'blur(10px)'
        }}>
          <p style={{ margin: 0, fontSize: '1.1rem', fontWeight: 'bold' }}>
            🕐 Time: {time.toLocaleString('de-DE', { 
              timeZone: 'Europe/Berlin',
              dateStyle: 'short',
              timeStyle: 'medium'
            })}
          </p>
        </div>
        <div style={{ fontSize: '0.9rem', opacity: 0.8, lineHeight: '1.6' }}>
          <p>📁 Directory: <code>/opt/nextjs/app</code></p>
          <p>🔧 Deploy: <code>nextjs-deploy</code></p>
          <p>📊 Status: <code>nextjs-status</code></p>
          <p>📄 Logs: <code>nextjs-logs</code></p>
        </div>
      </div>
    </div>
  )
}
INDEXJS

# Build application
cd /opt/nextjs/app
sudo -u nextjs pnpm install
sudo -u nextjs pnpm build

# Create systemd service
cat > /etc/systemd/system/nextjs.service << 'SERVICE'
[Unit]
Description=Next.js Application Server
After=network.target

[Service]
Type=simple
User=nextjs
Group=nextjs
WorkingDirectory=/opt/nextjs/app
Environment=NODE_ENV=production
Environment=NEXT_TELEMETRY_DISABLED=1
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
SERVICE

# Create management scripts
cat > /usr/local/bin/nextjs-status << 'STATUS'
#!/bin/bash
echo "📊 Next.js Application Status"
echo "=============================="
systemctl status nextjs --no-pager -l
echo ""
echo "🌐 URL: http://$(hostname -I | awk '{print $1}'):3000"
echo "📁 Directory: /opt/nextjs/app"
echo ""
echo "📈 Process:"
ps aux | grep "node.*server.js" | grep -v grep || echo "❌ Not running"
STATUS

cat > /usr/local/bin/nextjs-deploy << 'DEPLOY'
#!/bin/bash
echo "🚀 Next.js Deployment Instructions"
echo "===================================="
echo ""
echo "📂 App Directory: /opt/nextjs/app"
echo "👤 App User: nextjs"
echo ""
echo "🔄 Deployment steps:"
echo "1. systemctl stop nextjs"
echo "2. cp -r /opt/nextjs/app /opt/nextjs/backups/backup_$(date +%Y%m%d_%H%M%S)"
echo "3. Copy your production files to /opt/nextjs/app/"
echo "4. chown -R nextjs:nextjs /opt/nextjs/app"
echo "5. systemctl start nextjs"
echo ""
echo "📋 Required files:"
echo "- server.js (from .next/standalone)"
echo "- .next/static/ directory"
echo "- package.json"
DEPLOY

cat > /usr/local/bin/nextjs-logs << 'LOGS'
#!/bin/bash
echo "📄 Next.js Application Logs"
echo "============================="
journalctl -u nextjs -f
LOGS

chmod +x /usr/local/bin/nextjs-*

# Enable and start service
systemctl daemon-reload
systemctl enable nextjs.service
systemctl start nextjs.service

# Create MOTD
cat > /etc/motd << 'MOTD'

 _   _           _        _     
| \ | | _____  _| |_     (_)___ 
|  \| |/ _ \ \/ / __|    | / __|
| |\  |  __/>  <| |_  _  | \__ \
|_| \_|\___/_/\_\\__| (_) |_|___/

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   🚀 Next.js LXC Container Ready!
   
   🌐 URL: http://$(hostname -I | awk '{print $1}'):3000
   📁 App: /opt/nextjs/app
   
   Commands: nextjs-status | nextjs-deploy | nextjs-logs
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

MOTD

# Cleanup
apt-get autoremove -y
apt-get autoclean

echo "✅ Installation completed successfully!"
EOF

# Copy installation script to container and execute
pct push $CTID /tmp/nextjs-install-$CTID.sh /tmp/install.sh -perms 755
pct exec $CTID -- bash /tmp/install.sh || {
    msg_error "Installation in container failed"
}

# Clean up
pct exec $CTID -- rm /tmp/install.sh
rm /tmp/nextjs-install-$CTID.sh

msg_ok "Installed Next.js Application"

# Get container IP (wait a bit more for network)
sleep 3
IP=$(pct exec $CTID -- hostname -I 2>/dev/null | awk '{print $1}' || echo "")

# Final summary
echo -e "${GN}${APP} LXC Container has been successfully created!${CL}"
echo -e "${GN}Container ID: ${BL}$CTID${CL}"
if [ -n "$IP" ]; then
    echo -e "${GN}IP Address: ${BL}$IP${CL}"
    echo -e "${GN}Application URL: ${BL}http://$IP:3000${CL}"
else
    echo -e "${YW}IP Address: ${BL}Getting IP... Check with 'pct exec $CTID -- hostname -I'${CL}"
    echo -e "${YW}Application URL: ${BL}http://CONTAINER_IP:3000${CL}"
fi
echo ""
echo -e "${YW}Management Commands:${CL}"
echo -e "  ${BL}pct enter $CTID${CL} - Enter container"
echo -e "  ${BL}nextjs-status${CL} - Check application status"
echo -e "  ${BL}nextjs-deploy${CL} - Get deployment instructions"  
echo -e "  ${BL}nextjs-logs${CL} - View application logs"
echo ""
echo -e "${GN}🎉 Installation complete! The demo app should be running now.${CL}"
