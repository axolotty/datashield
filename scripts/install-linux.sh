#!/bin/bash
# =============================================================================
# DataShield IPv4 Blocklist - Installateur Linux
# =============================================================================

set -e

INSTALL_DIR="/opt/datashield"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# -----------------------------------------------------------------------------
[[ $EUID -ne 0 ]] && error "Ce script doit être exécuté en root (sudo)"

# -----------------------------------------------------------------------------
info "Vérification des dépendances..."
apt-get update -qq
apt-get install -y -qq curl ipset iptables git
info "Dépendances OK"

# -----------------------------------------------------------------------------
info "Installation dans $INSTALL_DIR..."
mkdir -p "$INSTALL_DIR"

# Symlink vers le script dans le repo — un simple git pull suffit pour mettre à jour
chmod +x "$SCRIPT_DIR/update.sh"
ln -sf "$SCRIPT_DIR/update.sh" "$INSTALL_DIR/update.sh"
info "Symlink créé : $INSTALL_DIR/update.sh → $SCRIPT_DIR/update.sh"

# Sauvegarder le chemin du repo pour faciliter les mises à jour
echo "$REPO_DIR" > "$INSTALL_DIR/repo.path"
info "Chemin du repo sauvegardé : $(cat "$INSTALL_DIR/repo.path")"

# Whitelist vide si inexistante
if [[ ! -f "$INSTALL_DIR/whitelist.txt" ]]; then
    cat > "$INSTALL_DIR/whitelist.txt" << 'WEOF'
# DataShield - Whitelist d'IPs à ne jamais bloquer
# Une IP par ligne, les lignes commençant par # sont ignorées
# Exemple :
# 203.0.113.10
WEOF
    info "Fichier whitelist créé : $INSTALL_DIR/whitelist.txt"
fi

# -----------------------------------------------------------------------------
info "Installation des unités systemd..."
cp "$REPO_DIR/systemd/datashield.service" /etc/systemd/system/
cp "$REPO_DIR/systemd/datashield-update.service" /etc/systemd/system/
cp "$REPO_DIR/systemd/datashield-update.timer" /etc/systemd/system/

systemctl daemon-reload
systemctl enable datashield.service
systemctl enable datashield-update.timer

# -----------------------------------------------------------------------------
info "Premier chargement de la blocklist..."
"$INSTALL_DIR/update.sh"

systemctl start datashield-update.timer

# -----------------------------------------------------------------------------
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}  DataShield installé avec succès !${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo "  Logs          : tail -f /var/log/datashield.log"
echo "  IPs actives   : ipset list datashield | grep 'Number of entries'"
echo "  Whitelist     : $INSTALL_DIR/whitelist.txt"
echo "  MàJ manuelle  : systemctl start datashield-update.service"
echo "  Prochain timer: systemctl list-timers datashield-update.timer"
echo ""
echo "  Mise à jour du script :"
echo "    cd $REPO_DIR && git pull"
echo ""
