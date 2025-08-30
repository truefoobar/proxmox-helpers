#!/usr/bin/env bash

# Copyright (c) 2025 Marcel Dubiel
# Author: Marcel Dubiel
# License: MIT
# Source: https://github.com/truefoobar/proxmox-helpers

# Load build functions
source <(curl -s https://raw.githubusercontent.com/truefoobar/proxmox-helpers/main/misc/build.func)

# App configuration
APP="Next.js"
TAGS="development;nodejs;web"
var_disk="8"
var_cpu="2"
var_ram="2048"
var_os="debian"
var_version="12"
NSAPP="nextjs"
var_unprivileged="1"

header_info
echo -e "Loading..."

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

default_settings

# Create LXC Container
msg_info "Creating LXC Container"
pct create $CTID \
  local:vztmpl/debian-12-standard_12.2-1_amd64.tar.zst \
  --arch amd64 \
  --cores $var_cpu \
  --hostname $NSAPP \
  --memory $var_ram \
  --net0 name=eth0,bridge=vmbr0,type=veth \
  --ostype debian \
  --rootfs local-lvm:$var_disk \
  --swap 512 \
  --unprivileged $var_unprivileged \
  --features nesting=1 \
  --startup order=3

msg_ok "Created LXC Container"

# Start container
msg_info "Starting LXC Container"
pct start $CTID
sleep 5
msg_ok "Started LXC Container"

# Install Next.js
msg_info "Installing Next.js Application"
pct exec $CTID -- bash <(curl -s https://raw.githubusercontent.com/truefoobar/proxmox-helpers/main/install/nextjs-install.sh)
msg_ok "Installed Next.js Application"

# Get IP and show summary
IP=$(pct exec $CTID -- hostname -I | awk '{print $1}')
echo -e "${GN}${APP} LXC Container has been successfully created!${CL}"
echo -e "${GN}Container ID: ${BL}$CTID${CL}"
echo -e "${GN}IP Address: ${BL}$IP${CL}"
echo -e "${GN}Application URL: ${BL}http://$IP:3000${CL}"
echo ""
echo -e "${YW}Management Commands:${CL}"
echo -e "  ${BL}pct enter $CTID${CL} - SSH into container"
echo -e "  ${BL}nextjs-status${CL} - Check application status"
echo -e "  ${BL}nextjs-deploy${CL} - Get deployment instructions"
echo -e "  ${BL}nextjs-logs${CL} - View application logs"
