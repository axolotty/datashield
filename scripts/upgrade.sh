#!/bin/bash
# =============================================================================
# DataShield IPv4 Blocklist - Mise à jour du projet depuis le repo git
# =============================================================================

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

[[ $EUID -ne 0 ]] && error "Ce script doit être exécuté en root (sudo)"

REPO_PATH_FILE="/opt/datashield/repo.path"
[[ -f "$REPO_PATH_FILE" ]] || error "Fichier repo.path introuvable — DataShield est-il installé via install-linux.sh ?"

REPO_DIR="$(cat "$REPO_PATH_FILE")"
[[ -d "$REPO_DIR/.git" ]] || error "Répertoire git introuvable : $REPO_DIR"

# -----------------------------------------------------------------------------
info "Mise à jour depuis le repo : $REPO_DIR"
cd "$REPO_DIR"

BEFORE=$(git rev-parse HEAD)
git pull || error "Échec du git pull"
AFTER=$(git rev-parse HEAD)

if [[ "$BEFORE" == "$AFTER" ]]; then
    info "Déjà à jour ($(git rev-parse --short HEAD))"
    exit 0
fi

info "Mis à jour : $(git rev-parse --short "$BEFORE") → $(git rev-parse --short "$AFTER")"

# Afficher les fichiers modifiés
echo ""
git diff --name-only "$BEFORE" "$AFTER"
echo ""

# Mettre à jour les unités systemd si modifiées
if git diff --name-only "$BEFORE" "$AFTER" | grep -q "^systemd/"; then
    info "Unités systemd modifiées — rechargement..."
    cp "$REPO_DIR/systemd/datashield.service" /etc/systemd/system/
    cp "$REPO_DIR/systemd/datashield-update.service" /etc/systemd/system/
    cp "$REPO_DIR/systemd/datashield-update.timer" /etc/systemd/system/
    systemctl daemon-reload
    systemctl restart datashield-update.timer
    info "systemd rechargé"
fi

# Le symlink pointe déjà sur le bon fichier — rien d'autre à faire
info "Mise à jour terminée. Le script update.sh est actif immédiatement via le symlink."
echo ""
