# DataShield Deployer

Scripts d'intégration de la [Data-Shield IPv4 Blocklist](https://github.com/duggytuxy/Data-Shield_IPv4_Blocklist) pour Linux (systemd) et UCG-Ultra (UniFi OS).

Blocklist source : ~100 000 IPs malveillantes, mise à jour toutes les 6h.

---

## Structure

```
datashield/
├── scripts/
│   ├── update.sh          # Script de mise à jour (Linux)
│   ├── update-ucg.sh      # Script de mise à jour (UCG-Ultra)
│   ├── install-linux.sh   # Installateur Linux
│   ├── install-ucg.sh     # Installateur UCG-Ultra
│   └── uninstall.sh       # Désinstallateur (Linux + UCG)
├── systemd/
│   ├── datashield.service         # Chargement au boot
│   ├── datashield-update.service  # Service de mise à jour
│   └── datashield-update.timer    # Timer toutes les 6h
├── whitelist.txt           # IPs à ne jamais bloquer (exemple)
└── README.md
```

---

## Installation rapide

### Linux (Debian/Ubuntu)

```bash
git clone <ton-repo> datashield
cd datashield
chmod +x scripts/*.sh
sudo scripts/install-linux.sh
```

Installe dans `/opt/datashield/`, configure systemd et lance un premier chargement.

### UCG-Ultra (UniFi OS)

Copier le projet sur l'UCG via SCP :

```bash
scp -r datashield/ root@192.168.1.1:/tmp/
```

Puis sur l'UCG :

```bash
cd /tmp/datashield
chmod +x scripts/*.sh
scripts/install-ucg.sh
```

Installe dans `/data/datashield/` (persistant aux updates), configure cron et hook on-boot.

---

## Configuration

### Whitelist

Avant l'installation, éditer `whitelist.txt` (ou `/opt/datashield/whitelist.txt` après install) pour y ajouter les IPs à ne jamais bloquer :

```
# Mon IP d'admin
203.0.113.10
# Monitoring Zabbix
198.51.100.42
```

### Changer l'URL de la blocklist

Modifier la variable `LIST_URL` dans le script `update.sh`. Les listes disponibles :

| Variante | Taille | URL |
|---|---|---|
| Full List | ~100k IPs | `prod_data-shield_ipv4_blocklist.txt` |
| Split A | 30k IPs | `prod_aa_data-shield_ipv4_blocklist.txt` |
| Split B | 30k IPs | `prod_ab_data-shield_ipv4_blocklist.txt` |
| Split C | 30k IPs | `prod_ac_data-shield_ipv4_blocklist.txt` |

---

## Commandes utiles

```bash
# Nombre d'IPs actives
ipset list datashield | grep "Number of entries"

# Tester si une IP est bloquée
ipset test datashield 185.220.101.1

# Voir les règles iptables
iptables -L INPUT -n --line-numbers | grep datashield
iptables -L FORWARD -n --line-numbers | grep datashield

# Logs
tail -f /var/log/datashield.log

# Mise à jour manuelle (Linux)
systemctl start datashield-update.service

# Mise à jour manuelle (UCG)
/data/datashield/update.sh

# Prochain timer (Linux)
systemctl list-timers datashield-update.timer
```

---

## Désinstallation

```bash
sudo scripts/uninstall.sh
```

Supprime les règles iptables, le ipset, les unités systemd (Linux) ou le cron/hook (UCG), et les fichiers installés.

---

## Sens du trafic

> ✅ **WAN → LAN uniquement** (inbound) — c'est l'usage prévu et configuré par ces scripts.  
> ⛔ Ne pas appliquer en sortie LAN → WAN.

---

## Crédits

- Blocklist source : [duggytuxy/Data-Shield_IPv4_Blocklist](https://github.com/duggytuxy/Data-Shield_IPv4_Blocklist) — Duggy Tuxy (Laurent Minne), licence GNU GPLv3
- Scripts d'intégration : usage libre
