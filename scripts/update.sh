#!/bin/bash
# =============================================================================
# DataShield IPv4 Blocklist - Update Script
# https://github.com/duggytuxy/Data-Shield_IPv4_Blocklist
# =============================================================================

LIST_URL="https://raw.githubusercontent.com/duggytuxy/Data-Shield_IPv4_Blocklist/refs/heads/main/prod_data-shield_ipv4_blocklist.txt"
IPSET_NAME="datashield"
TMP_FILE="/tmp/datashield_tmp.txt"
LOG_FILE="/var/log/datashield.log"
WHITELIST_FILE="/opt/datashield/whitelist.txt"

# -----------------------------------------------------------------------------
log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"; }

# -----------------------------------------------------------------------------
# Vérification des dépendances
# -----------------------------------------------------------------------------
for cmd in curl ipset iptables; do
    command -v "$cmd" &>/dev/null || { log "ERREUR: '$cmd' manquant — apt install $cmd"; exit 1; }
done

# -----------------------------------------------------------------------------
# Téléchargement
# -----------------------------------------------------------------------------
log "Téléchargement de la blocklist..."
curl -sf --max-time 60 "$LIST_URL" -o "$TMP_FILE" || {
    log "ERREUR: Échec du téléchargement (URL: $LIST_URL)"
    exit 1
}

TOTAL=$(grep -cv "^#\|^$" "$TMP_FILE")
log "$TOTAL IPs récupérées depuis la source"

# -----------------------------------------------------------------------------
# Suppression des IPs whitelistées
# -----------------------------------------------------------------------------
if [[ -f "$WHITELIST_FILE" ]]; then
    BEFORE=$TOTAL
    while IFS= read -r wip; do
        [[ "$wip" =~ ^#|^$ ]] && continue
        sed -i "/^${wip}$/d" "$TMP_FILE"
    done < "$WHITELIST_FILE"
    TOTAL=$(grep -cv "^#\|^$" "$TMP_FILE")
    log "Whitelist appliquée — $((BEFORE - TOTAL)) IPs exclues, $TOTAL IPs restantes"
fi

# -----------------------------------------------------------------------------
# Création / rechargement atomique du ipset
# -----------------------------------------------------------------------------
if ! ipset list "$IPSET_NAME" &>/dev/null; then
    ipset create "$IPSET_NAME" hash:ip maxelem 200000
    log "ipset '$IPSET_NAME' créé"
fi

ipset create "${IPSET_NAME}_tmp" hash:ip maxelem 200000 2>/dev/null \
    || ipset flush "${IPSET_NAME}_tmp"

# Chargement avec barre de progression
COUNT=0
STEP=$((TOTAL / 50))
[[ $STEP -lt 1 ]] && STEP=1

progress_bar() {
    local current=$1 total=$2
    local filled=$(( current * 50 / total ))
    local empty=$(( 50 - filled ))
    local pct=$(( current * 100 / total ))
    printf "\r  [%-50s] %d%% (%d/%d)" \
        "$(printf '#%.0s' $(seq 1 $filled))$(printf '.%.0s' $(seq 1 $empty))" \
        "$pct" "$current" "$total"
}

while IFS= read -r ip; do
    ipset add "${IPSET_NAME}_tmp" "$ip" 2>/dev/null
    (( COUNT++ ))
    (( COUNT % STEP == 0 )) && progress_bar "$COUNT" "$TOTAL"
done < <(grep -v "^#\|^$" "$TMP_FILE")

progress_bar "$TOTAL" "$TOTAL"
printf "\n"

ipset swap "${IPSET_NAME}_tmp" "$IPSET_NAME"
ipset destroy "${IPSET_NAME}_tmp"
rm -f "$TMP_FILE"

# -----------------------------------------------------------------------------
# Règles iptables (ajout uniquement si absentes)
# -----------------------------------------------------------------------------
for CHAIN in INPUT FORWARD; do
    if ! iptables -C "$CHAIN" -m set --match-set "$IPSET_NAME" src -j DROP 2>/dev/null; then
        iptables -I "$CHAIN" -m set --match-set "$IPSET_NAME" src -j DROP
        log "Règle iptables ajoutée sur $CHAIN"
    fi
done

LOADED=$(ipset list "$IPSET_NAME" | grep "Number of entries" | awk '{print $NF}')
log "Terminé — $LOADED IPs actives dans le blocklist"
