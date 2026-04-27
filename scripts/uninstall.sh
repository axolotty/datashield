#!/bin/bash
# =============================================================================
# DataShield IPv4 Blocklist - Désinstallateur
# Supporte Linux (systemd) et UCG-Ultra (UniFi OS)
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }

[[ $EUID -ne 0 ]] && echo -e "${RED}[ERROR]${NC} Root requis" && exit 1

echo ""
warn "Cette opération va supprimer DataShield et toutes ses règles firewall."
read -rp "Confirmer ? (oui/non) : " CONFIRM
[[ "$CONFIRM" != "oui" ]] && echo "Annulé." && exit 0

# Supprimer les règles iptables
for CHAIN in INPUT FORWARD; do
    while iptables -C "$CHAIN" -m set --match-set datashield src -j DROP 2>/dev/null; do
        iptables -D "$CHAIN" -m set --match-set datashield src -j DROP
        info "Règle iptables supprimée sur $CHAIN"
    done
done

# Supprimer le ipset
if ipset list datashield &>/dev/null; then
    ipset flush datashield
    ipset destroy datashield
    info "ipset 'datashield' supprimé"
fi

# Linux / systemd
if command -v systemctl &>/dev/null; then
    for unit in datashield.service datashield-update.service datashield-update.timer; do
        if systemctl list-unit-files "$unit" &>/dev/null; then
            systemctl stop "$unit" 2>/dev/null || true
            systemctl disable "$unit" 2>/dev/null || true
            rm -f "/etc/systemd/system/$unit"
            info "Unité systemd supprimée : $unit"
        fi
    done
    systemctl daemon-reload
    rm -rf /opt/datashield
    info "Répertoire /opt/datashield supprimé"
fi

# UCG-Ultra / UniFi OS
if [[ -d "/data/datashield" ]]; then
    rm -rf /data/datashield
    info "Répertoire /data/datashield supprimé"
fi
if [[ -f "/data/on_boot.d/99-datashield.sh" ]]; then
    rm -f /data/on_boot.d/99-datashield.sh
    info "Hook on-boot supprimé"
fi

# Cron
( crontab -l 2>/dev/null | grep -v "datashield" ) | crontab - 2>/dev/null || true
info "Entrée cron supprimée"

echo ""
info "DataShield complètement désinstallé."
echo ""
