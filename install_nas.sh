#!/bin/bash
# ============================================================
#  Script d'installation NAS — Debian 13 + OMV + Docker + Jellyfin
#  Usage : coller ce script en SSH sur ton Debian fraîchement installé
# ============================================================

set -e  # Arrêt immédiat si une commande échoue

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

log()    { echo -e "${GREEN}[✔]${NC} $1"; }
warn()   { echo -e "${YELLOW}[!]${NC} $1"; }
error()  { echo -e "${RED}[✘]${NC} $1"; exit 1; }
section(){ echo -e "\n${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; echo -e "${CYAN}  $1${NC}"; echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; }

# Vérification root
if [ "$EUID" -ne 0 ]; then
  error "Lance ce script en tant que root : sudo bash install_nas.sh"
fi

# ─────────────────────────────────────────
section "1/5 — Mise à jour du système"
# ─────────────────────────────────────────
apt update && apt upgrade -y
apt install -y curl wget gnupg2 ca-certificates lsb-release
log "Système à jour"

# ─────────────────────────────────────────
section "2/5 — Installation OpenMediaVault"
# ─────────────────────────────────────────
warn "Téléchargement et lancement du script officiel OMV (5-15 min)..."
wget -O /tmp/omv_install.sh https://github.com/OpenMediaVault-Plugin-Developers/installScript/raw/master/install
chmod +x /tmp/omv_install.sh
bash /tmp/omv_install.sh
log "OpenMediaVault installé"

# ─────────────────────────────────────────
section "3/5 — Installation OMV-Extras"
# ─────────────────────────────────────────
warn "Installation de OMV-Extras (plugins Docker, etc.)..."
wget -O /tmp/omv_extras.sh https://github.com/OpenMediaVault-Plugin-Developers/packages/raw/master/install
chmod +x /tmp/omv_extras.sh
bash /tmp/omv_extras.sh
log "OMV-Extras installé"

# ─────────────────────────────────────────
section "4/5 — Installation Docker"
# ─────────────────────────────────────────
# Ajout du dépôt officiel Docker
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
  https://download.docker.com/linux/debian \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  tee /etc/apt/sources.list.d/docker.list > /dev/null

apt update
apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
systemctl enable docker
systemctl start docker
log "Docker installé et démarré"

# ─────────────────────────────────────────
section "5/5 — Déploiement Jellyfin"
# ─────────────────────────────────────────
mkdir -p /srv/jellyfin/{config,cache}
mkdir -p /srv/media/{films,series,musique}

cat > /srv/jellyfin/docker-compose.yml <<'EOF'
services:
  jellyfin:
    image: jellyfin/jellyfin:latest
    container_name: jellyfin
    network_mode: host
    volumes:
      - /srv/jellyfin/config:/config
      - /srv/jellyfin/cache:/cache
      - /srv/media:/media
    restart: unless-stopped
    environment:
      - JELLYFIN_PublishedServerUrl=http://localhost:8096
EOF

docker compose -f /srv/jellyfin/docker-compose.yml up -d
log "Jellyfin déployé"

# ─────────────────────────────────────────
section "✅ Installation terminée !"
# ─────────────────────────────────────────
IP=$(hostname -I | awk '{print $1}')
echo ""
echo -e "  ${GREEN}Interface OMV     :${NC} http://$IP"
echo -e "  ${GREEN}Login OMV         :${NC} admin / openmediavault"
echo -e "  ${GREEN}Jellyfin          :${NC} http://$IP:8096"
echo -e "  ${GREEN}Médias            :${NC} /srv/media/{films,series,musique}"
echo ""
warn "⚠️  Pense à changer le mot de passe OMV immédiatement !"
warn "⚠️  Le système va redémarrer dans 10 secondes..."
sleep 10
reboot
