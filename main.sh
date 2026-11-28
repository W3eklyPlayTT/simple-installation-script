#!/usr/bin/env bash
set -euo pipefail

# One-time setup for an Ubuntu Server SMB share on the local network.
SHARE_USER="nasuser"
SHARE_PATH="/srv/shared"

sudo apt update
sudo apt install -y samba

if ! id -u "$SHARE_USER" >/dev/null 2>&1; then
  sudo adduser --disabled-password --gecos "" "$SHARE_USER"
fi

read -r -s -p "Choose a password for the NAS share: " SHAREPASS
printf '\n'
read -r -s -p "Type it again: " SHAREPASS2
printf '\n'
if [[ "$SHAREPASS" != "$SHAREPASS2" ]]; then
  echo "Passwords did not match. Run the script again."
  exit 1
fi

if sudo pdbedit -L 2>/dev/null | cut -d: -f1 | grep -Fxq "$SHARE_USER"; then
  printf '%s\n%s\n' "$SHAREPASS" "$SHAREPASS" | sudo smbpasswd -s "$SHARE_USER"
else
  printf '%s\n%s\n' "$SHAREPASS" "$SHAREPASS" | sudo smbpasswd -s -a "$SHARE_USER"
fi
unset SHAREPASS SHAREPASS2

sudo install -d -o "$SHARE_USER" -g "$SHARE_USER" -m 0770 "$SHARE_PATH"

if ! sudo grep -q '^\[Shared\]$' /etc/samba/smb.conf; then
  sudo cp -n /etc/samba/smb.conf /etc/samba/smb.conf.before-nas-share
  sudo tee -a /etc/samba/smb.conf >/dev/null <<'SMBEOF'

[Shared]
path = /srv/shared
browseable = yes
read only = no
valid users = nasuser
SMBEOF
fi

sudo systemctl enable --now smbd
sudo systemctl restart smbd

SERVER_IP="$(hostname -I | awk '{print $1}')"
printf '\nSetup complete.\n'
printf 'Mac: Finder > Go > Connect to Server > smb://%s/Shared\n' "$SERVER_IP"
printf 'Sign in as: %s\n' "$SHARE_USER"
printf 'Windows: \\\\%s\\Shared\n' "$SERVER_IP"
