#!/usr/bin/env bash

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
echo_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }

echo_info "Starting Next.js LXC Installation..."

# System update
echo_info "Updating system..."
apt-get update && apt-get upgrade -y

# Install dependencies
echo_info "Installing dependencies..."
apt-get install -y curl wget gnupg2 software-properties-common

# Install Node.js 24
echo_info "Installing Node.js 24..."
curl -fsSL https://deb.nodesource.com/setup_24.x | bash -
apt-get install -y nodejs

# Install pnpm
echo_info "Installing pnpm..."
npm install -g pnpm

# Create nextjs user
echo_info "Creating nextjs user..."
adduser --system --group --home /opt/nextjs --shell /bin/bash nextjs
mkdir -p /opt/nextjs/app /opt/nextjs/backups
chown -R nextjs:nextjs /opt/nextjs

# Set timezone
timedatectl set-timezone Europe/Berlin

# Create Next.js application
echo_info "Creating Next.js application..."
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
          Your Next.js application is running successfully in a Proxmox LXC container!
        </p>
        <div style={{
          background: 'rgba(255,255,255,0.1)',
          borderRadius: '15px',
          padding: '1.5rem',
          marginBottom: '2rem',
          backdropFilter: 'blur(10px)'
        }}>
          <p style={{ margin: 0, fontSize: '1.1rem', fontWeight: 'bold' }}>
            🕐 Current Time: {time.toLocaleString('de-DE', { 
              timeZone: 'Europe/Berlin',
              dateStyle: 'full',
              timeStyle: 'medium'
            })}
          </p>
        </div>
        <div style={{ fontSize: '0.9rem', opacity: 0.8, lineHeight: '1.6' }}>
          <p>📁 App Directory: <code>/opt/nextjs/app</code></p>
          <p>🔧 Deploy Command: <code>nextjs-deploy</code></p>
          <p>📊 Status Check: <code>nextjs-status</code></p>
          <p>📄 View Logs: <code>nextjs-logs</code></p>
        </div>
      </div>
    </div>
  )
}
INDEXJS

# Build application
echo_info "Building application..."
cd /opt/nextjs/app
sudo -u nextjs pnpm install
sudo -u nextjs pnpm build

# Create systemd service
echo_info "Creating systemd service..."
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
echo_info "Creating management scripts..."

# Status script
cat > /usr/local/bin/nextjs-status << 'STATUS'
#!/bin/bash
echo "📊 Next.js Application Status"
echo "=============================="
systemctl status nextjs --no-pager -l
echo ""
echo "🌐 URL: http://$(hostname -I | awk '{print $1}'):3000"
echo "📁 Dir: /opt/nextjs/app"
echo ""
echo "📈 Process:"
ps aux | grep "node.*server.js" | grep -v grep || echo "❌ Not running"
STATUS

# Deploy script  
cat > /usr/local/bin/nextjs-deploy << 'DEPLOY'
#!/bin/bash
echo "🚀 Next.js Deployment Instructions"
echo "===================================="
echo ""
echo "📂 App Directory: /opt/nextjs/app"
echo "👤 App User: nextjs"
echo ""
echo "🔄 Steps to deploy your app:"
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

# Logs script
cat > /usr/local/bin/nextjs-logs << 'LOGS'
#!/bin/bash
echo "📄 Next.js Application Logs"
echo "============================="
journalctl -u nextjs -f
LOGS

chmod +x /usr/local/bin/nextjs-*

# Enable and start service
echo_info "Starting Next.js service..."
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

echo_success "✅ Next.js installation completed!"
echo_info "🌐 Access: http://$(hostname -I | awk '{print $1}'):3000"
