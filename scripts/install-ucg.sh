#!/bin/bash
# =============================================================================
# DataShield IPv4 Blocklist - Installateur UCG-Ultra (UniFi OS)
# =============================================================================

set -e

INSTALL_DIR="/data/datashield"
ONBOOT_DIR="/data/on_boot.d"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# -----------------------------------------------------------------------------
[[ $EUID -ne 0 ]] && error "Ce script doit être exécuté en root"

# -----------------------------------------------------------------------------
info "Vérification de l'environnement UniFi OS..."
[[ -d "/data" ]] || error "/data introuvable — ce script est prévu pour UCG-Ultra/UniFi OS"
command -v ipset &>/dev/null   || error "ipset non disponible sur cet appareil"
command -v iptables &>/dev/null || error "iptables non disponible sur cet appareil"
info "Environnement OK"

# -----------------------------------------------------------------------------
info "Installation dans $INSTALL_DIR..."
mkdir -p "$INSTALL_DIR"
mkdir -p "$ONBOOT_DIR"

cp "$SCRIPT_DIR/update-ucg.sh" "$INSTALL_DIR/update.sh"
chmod +x "$INSTALL_DIR/update.sh"

# Whitelist
if [[ ! -f "$INSTALL_DIR/whitelist.txt" ]]; then
    cat > "$INSTALL_DIR/whitelist.txt" << 'WEOF'
# DataShield UCG - Whitelist
# Une IP par ligne, # = commentaire
# Exemple :
# 203.0.113.10
WEOF
    info "Fichier whitelist créé : $INSTALL_DIR/whitelist.txt"
fi

# -----------------------------------------------------------------------------
info "Installation du hook on-boot..."
cat > "$ONBOOT_DIR/99-datashield.sh" << 'EOF'
#!/bin/bash
# DataShield - rechargement au boot
sleep 30
/data/datashield/update.sh >> /var/log/datashield.log 2>&1
EOF
chmod +x "$ONBOOT_DIR/99-datashield.sh"
info "Hook on-boot installé : $ONBOOT_DIR/99-datashield.sh"

# -----------------------------------------------------------------------------
info "Installation du cron (toutes les 6h)..."
CRON_LINE="0 */6 * * * /data/datashield/update.sh >> /var/log/datashield.log 2>&1"
( crontab -l 2>/dev/null | grep -v "datashield"; echo "$CRON_LINE" ) | crontab -
info "Cron installé"

# -----------------------------------------------------------------------------
info "Premier chargement de la blocklist..."
"$INSTALL_DIR/update.sh"

# -----------------------------------------------------------------------------
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}  DataShield UCG installé avec succès !${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo "  Logs          : tail -f /var/log/datashield.log"
echo "  IPs actives   : ipset list datashield | grep 'Number of entries'"
echo "  Whitelist     : $INSTALL_DIR/whitelist.txt"
echo "  MàJ manuelle  : $INSTALL_DIR/update.sh"
echo ""
warn "Rappel : après un update UniFi OS, vérifier que le hook on-boot est toujours présent :"
warn "  ls -la $ONBOOT_DIR/"
echo ""
