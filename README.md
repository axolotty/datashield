# DataShield Deployer

> Scripts d'intégration de la [Data-Shield IPv4 Blocklist](https://github.com/duggytuxy/Data-Shield_IPv4_Blocklist) pour serveurs Linux.

Charge et maintient à jour une blocklist d'environ **100 000 IPs malveillantes** via `ipset` + `iptables`, avec mise à jour automatique toutes les **6 heures** grâce à systemd.

---

## Fonctionnalités

- Chargement atomique de la blocklist via `ipset swap` (zéro interruption à la mise à jour)
- Barre de progression lors du chargement de l'ipset
- Mise à jour automatique toutes les 6h via timer systemd
- Rechargement au boot via service systemd
- Support d'une whitelist locale pour ne jamais bloquer vos IPs légitimes
- Installateur, désinstallateur et script de mise à jour en une commande
- Symlink vers le repo git — un `upgrade.sh` suffit pour tout mettre à jour
- Log horodaté dans `/var/log/datashield.log`

---

## Prérequis

- Linux avec systemd (Debian 11+, Ubuntu 22.04+, etc.)
- `curl`, `ipset`, `iptables`, `git` (installés automatiquement par le script)
- Accès root

---

## Installation

```bash
git clone https://github.com/axolotty/datashield.git
cd datashield
chmod +x scripts/*.sh
sudo scripts/install-linux.sh
```

Le script effectue dans l'ordre :
1. Installation des dépendances (`curl`, `ipset`, `iptables`, `git`)
2. Création d'un symlink `/opt/datashield/update.sh` → `scripts/update.sh` dans le repo
3. Sauvegarde du chemin du repo dans `/opt/datashield/repo.path`
4. Copie de `whitelist.txt` vers `/opt/datashield/whitelist.txt`, sauf si ce fichier existe déjà
5. Installation et activation des unités systemd
6. Premier chargement de la blocklist

---

## Mise à jour

```bash
sudo scripts/upgrade.sh
```

Le script `upgrade.sh` :
- Récupère le chemin du repo depuis `/opt/datashield/repo.path`
- Fait un `git pull`
- Affiche les fichiers modifiés
- Recharge systemd automatiquement si les unités ont changé
- Aucune recopie nécessaire — le symlink pointe toujours sur la bonne version

> **Installation existante sans symlink ?** Faire la bascule une seule fois :
> ```bash
> ln -sf ~/datashield/scripts/update.sh /opt/datashield/update.sh
> echo ~/datashield > /opt/datashield/repo.path
> ```

---

## Structure du projet

```
datashield/
├── scripts/
│   ├── update.sh           # Téléchargement et rechargement de la blocklist
│   ├── install-linux.sh    # Installateur
│   ├── upgrade.sh          # Mise à jour depuis le repo git
│   └── uninstall.sh        # Désinstallateur complet
├── systemd/
│   ├── datashield.service          # Chargement au démarrage du système
│   ├── datashield-update.service   # Service de mise à jour ponctuelle
│   └── datashield-update.timer     # Timer toutes les 6h
├── whitelist.txt            # IPs à ne jamais bloquer (à compléter avant install)
├── LICENSE
└── README.md
```

---

## Configuration

### Whitelist

Avant l'installation, renseigner `whitelist.txt` avec les IPs à exclure de tout blocage (IP d'admin, monitoring, etc.) :

```
# IP d'administration
203.0.113.10
# Monitoring Zabbix
198.51.100.42
```

À la première installation, ce fichier est copié vers `/opt/datashield/whitelist.txt`. **Après l'installation, c'est cette copie qu'il faut modifier** : elle est relue à chaque mise à jour, sans réinstallation, et n'est jamais écrasée par l'installateur.

### Changer la variante de liste

Par défaut le script utilise la **Full List** (~100k IPs). Pour les environnements avec des contraintes mémoire, éditer la variable `LIST_URL` dans `scripts/update.sh` :

| Variante  | Taille    | Fichier source                           |
|-----------|-----------|------------------------------------------|
| Full List | ~100k IPs | `prod_data-shield_ipv4_blocklist.txt`    |
| Split A   | ~30k IPs  | `prod_aa_data-shield_ipv4_blocklist.txt` |
| Split B   | ~30k IPs  | `prod_ab_data-shield_ipv4_blocklist.txt` |
| Split C   | ~30k IPs  | `prod_ac_data-shield_ipv4_blocklist.txt` |

Les URLs raw sont disponibles sur GitHub, GitLab, jsDelivr CDN, BitBucket et Codeberg — voir le [README source](https://github.com/duggytuxy/Data-Shield_IPv4_Blocklist).

---

## Sens du trafic

> ✅ **WAN → LAN uniquement** — la blocklist filtre le trafic entrant depuis Internet.  
> ⛔ **Ne pas appliquer en LAN → WAN** — risque de bloquer des flux légitimes sortants.

Les règles sont appliquées sur les chaînes `INPUT` et `FORWARD`.

---

## Commandes utiles

```bash
# Nombre d'IPs actives dans le blocklist
ipset list datashield | grep "Number of entries"

# Vérifier si une IP spécifique est bloquée
ipset test datashield 185.220.101.1

# Afficher les règles iptables actives
iptables -L INPUT -n --line-numbers | grep datashield
iptables -L FORWARD -n --line-numbers | grep datashield

# Suivre les logs en temps réel
tail -f /var/log/datashield.log

# Déclencher une mise à jour manuelle de la blocklist
systemctl start datashield-update.service

# Voir la date de la prochaine mise à jour planifiée
systemctl list-timers datashield-update.timer

# Statut général
systemctl status datashield.service

# Mettre à jour les scripts depuis le repo
sudo scripts/upgrade.sh
```

---

## Désinstallation

```bash
sudo scripts/uninstall.sh
```

Supprime dans l'ordre : les règles `iptables`, le `ipset`, les unités systemd, et le répertoire `/opt/datashield`.

---

## Licence

Les scripts de ce dépôt sont distribués sous licence **MIT** — voir [LICENSE](./LICENSE).

La blocklist source [Data-Shield IPv4 Blocklist Community](https://github.com/duggytuxy/Data-Shield_IPv4_Blocklist) est l'œuvre de **Duggy Tuxy (Laurent Minne)** et reste distribuée sous licence **GNU GPL v3**.
