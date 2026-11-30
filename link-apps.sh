#!/usr/bin/env bash
# ==============================================================================
# Usenet-Kompass - Automatischer App-Linker (link-apps.sh)
#
# Verknüpft vollautomatisch über die REST-APIs:
#   - Prowlarr  <-->  Sonarr (fullSync)
#   - Prowlarr  <-->  Radarr (fullSync)
#   - Sonarr    <-->  NZBGet / SABnzbd + Root-Folder (/data/media/tv)
#   - Radarr    <-->  NZBGet / SABnzbd + Root-Folder (/data/media/movies)
# ==============================================================================

set -e

# Farben & Formatierung
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${CYAN}${BOLD}"
echo "=================================================================="
echo "          🧭  U S E N E T - K O M P A S S                      "
echo "              AUTOMATISCHER APP-LINKER                          "
echo "=================================================================="
echo -e "${NC}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${1:-$SCRIPT_DIR}"
if [ ! -d "$INSTALL_DIR/config" ] && [ -d "$(pwd)/config" ]; then
    INSTALL_DIR="$(pwd)"
fi
CONFIG_DIR="$INSTALL_DIR/config"

if [ ! -d "$CONFIG_DIR" ]; then
    echo -e "${RED}Fehler: Kein 'config'-Verzeichnis in $INSTALL_DIR gefunden!${NC}"
    echo "Bitte führe dieses Skript direkt im Usenet-Installationsordner aus."
    exit 1
fi

# Port-Konfiguration aus .env laden (falls vorhanden), ansonsten Standard-Ports nutzen
PORT_PROWLARR=9696
PORT_SONARR=8989
PORT_RADARR=7878
PORT_SABNZBD=8080
PORT_NZBGET=6789

if [ -f "$INSTALL_DIR/.env" ]; then
    while IFS='=' read -r key val || [ -n "$key" ]; do
        [[ "$key" =~ ^[[:space:]]*# ]] && continue
        [[ -z "$key" ]] && continue
        key=$(echo "$key" | tr -d '[:space:]')
        val=$(echo "$val" | tr -d '[:space:]' | tr -d '"' | tr -d "'")
        case "$key" in
            PORT_PROWLARR) [ -n "$val" ] && PORT_PROWLARR="$val" ;;
            PORT_SONARR)   [ -n "$val" ] && PORT_SONARR="$val" ;;
            PORT_RADARR)   [ -n "$val" ] && PORT_RADARR="$val" ;;
            PORT_SABNZBD)  [ -n "$val" ] && PORT_SABNZBD="$val" ;;
            PORT_NZBGET)   [ -n "$val" ] && PORT_NZBGET="$val" ;;
        esac
    done < "$INSTALL_DIR/.env"
fi

echo -e "${CYAN}▶ Prüfe Erreichbarkeit der APIs & lese Konfigurationen aus...${NC}"

# REST-POST mit Statusprüfung: liefert Erfolg nur bei HTTP 2xx (Code steht danach in $API_STATUS)
FAILURES=0
API_STATUS=""
api_post() {
    local url="$1" key="$2" payload="$3"
    API_STATUS=$(curl -s -o /dev/null -w '%{http_code}' -X POST \
        -H "Content-Type: application/json" \
        -H "X-Api-Key: $key" \
        -d "$payload" \
        "$url" 2>/dev/null || true)
    [[ "$API_STATUS" =~ ^2[0-9][0-9]$ ]]
}

report() {
    # report <erfolgreich?> <Text>
    if [ "$1" = true ]; then
        echo -e "  ${GREEN}✓ $2${NC}"
    else
        echo -e "  ${YELLOW}⚠ $2 – fehlgeschlagen (HTTP ${API_STATUS:-000}). Bitte in der Weboberfläche prüfen.${NC}"
        FAILURES=$((FAILURES + 1))
    fi
}

# Text für JSON-Strings escapen (Backslash und Anführungszeichen), z. B. für Passwörter
json_escape() {
    local v="$1"
    v="${v//\\/\\\\}"
    v="${v//\"/\\\"}"
    printf '%s' "$v"
}

# 1.0 WARTE BIS APIS BEREIT SIND
wait_for_api() {
    local name="$1"
    local port="$2"
    local path="$3"
    local max_wait=120
    local waited=0
    
    printf "  Warte auf %s (Port %s)... " "$name" "$port"
    while ! curl -s --connect-timeout 2 "http://localhost:${port}${path}" &>/dev/null; do
        sleep 2
        waited=$((waited + 2))
        if [ "$waited" -ge "$max_wait" ]; then
            echo -e "${YELLOW}[TIMEOUT - Fahre fort]${NC}"
            return 1
        fi
    done
    echo -e "${GREEN}✓ Bereit!${NC}"
    return 0
}

wait_for_api "Prowlarr" "$PORT_PROWLARR" "/ping" || true
wait_for_api "Sonarr"   "$PORT_SONARR"   "/ping" || true
wait_for_api "Radarr"   "$PORT_RADARR"   "/ping" || true

# 2.0 API-KEYS EXTRAHIEREN
extract_xml_key() {
    local file="$1"
    if [ -f "$file" ]; then
        grep -oPm1 "(?<=<ApiKey>)[^<]+" "$file" 2>/dev/null || sed -n 's/.*<ApiKey>\(.*\)<\/ApiKey>.*/\1/p' "$file" 2>/dev/null || true
    fi
}

PROWLARR_KEY=""
SONARR_KEY=""
RADARR_KEY=""

for _ in {1..20}; do
    PROWLARR_KEY=$(extract_xml_key "$CONFIG_DIR/prowlarr/config.xml")
    SONARR_KEY=$(extract_xml_key "$CONFIG_DIR/sonarr/config.xml")
    RADARR_KEY=$(extract_xml_key "$CONFIG_DIR/radarr/config.xml")
    if [ -n "$PROWLARR_KEY" ] && [ -n "$SONARR_KEY" ] && [ -n "$RADARR_KEY" ]; then
        break
    fi
    sleep 2
done

if [ -z "$PROWLARR_KEY" ] || [ -z "$SONARR_KEY" ] || [ -z "$RADARR_KEY" ]; then
    echo -e "${RED}Fehler: Konnte nicht alle API-Keys finden.${NC}"
    echo "  Prowlarr Key: ${PROWLARR_KEY:-'FEHLT'}"
    echo "  Sonarr Key:   ${SONARR_KEY:-'FEHLT'}"
    echo "  Radarr Key:   ${RADARR_KEY:-'FEHLT'}"
    echo "Laufen alle Docker-Container? Bitte warte ein paar Sekunden und starte das Skript erneut."
    exit 1
fi

echo -e "${GREEN}✓ Alle Servarr-API-Keys erfolgreich ermittelt.${NC}"

# Downloader erkennen: maßgeblich ist der aktive (nicht auskommentierte) Dienst in der docker-compose.yml
DOWNLOADER_TYPE=""
COMPOSE_FILE="$INSTALL_DIR/docker-compose.yml"
if [ -f "$COMPOSE_FILE" ]; then
    if grep -qE '^[[:space:]]+sabnzbd:[[:space:]]*$' "$COMPOSE_FILE"; then
        DOWNLOADER_TYPE="sabnzbd"
    elif grep -qE '^[[:space:]]+nzbget:[[:space:]]*$' "$COMPOSE_FILE"; then
        DOWNLOADER_TYPE="nzbget"
    fi
fi
# Fallback ohne Compose-Datei: Konfigurationsdateien (nicht nur leere Ordner) auswerten
if [ -z "$DOWNLOADER_TYPE" ]; then
    if [ -f "$CONFIG_DIR/sabnzbd/sabnzbd.ini" ]; then
        DOWNLOADER_TYPE="sabnzbd"
    elif [ -f "$CONFIG_DIR/nzbget/nzbget.conf" ]; then
        DOWNLOADER_TYPE="nzbget"
    fi
fi

# Docker-Befehl ermitteln (für Neustarts nach Konfigurationsänderungen)
DOCKER_BIN="docker"
if ! docker ps &>/dev/null && command -v sudo &>/dev/null; then
    DOCKER_BIN="sudo docker"
fi

# Dienst neu starten – bevorzugt über das Compose-Projekt im Installationsordner,
# damit nie ein gleichnamiger Container eines anderen Stacks getroffen wird.
restart_service() {
    local svc="$1"
    if [ -f "$COMPOSE_FILE" ] && (cd "$INSTALL_DIR" && $DOCKER_BIN compose restart "$svc") >/dev/null 2>&1; then
        return 0
    fi
    $DOCKER_BIN restart "$svc" >/dev/null 2>&1 || true
}

# 3.0 ROOT FOLDERS IN SONARR & RADARR ANLEGEN
echo -e "\n${CYAN}▶ Richte Medien-Verzeichnisse (Root Folders) ein...${NC}"

# Sonarr: /data/media/tv
EXISTING_SONARR_RF=$(curl -s -H "X-Api-Key: $SONARR_KEY" "http://localhost:${PORT_SONARR}/api/v3/rootfolder" 2>/dev/null || true)
if [[ "$EXISTING_SONARR_RF" != *"/data/media/tv"* ]]; then
    if api_post "http://localhost:${PORT_SONARR}/api/v3/rootfolder" "$SONARR_KEY" '{"path": "/data/media/tv"}'; then
        report true "Sonarr Root-Folder angelegt: /data/media/tv."
    else
        report false "Sonarr Root-Folder angelegt: /data/media/tv"
    fi
else
    echo -e "  ${GREEN}✓ Sonarr Root-Folder bereits vorhanden: /data/media/tv${NC}"
fi

# Radarr: /data/media/movies
EXISTING_RADARR_RF=$(curl -s -H "X-Api-Key: $RADARR_KEY" "http://localhost:${PORT_RADARR}/api/v3/rootfolder" 2>/dev/null || true)
if [[ "$EXISTING_RADARR_RF" != *"/data/media/movies"* ]]; then
    if api_post "http://localhost:${PORT_RADARR}/api/v3/rootfolder" "$RADARR_KEY" '{"path": "/data/media/movies"}'; then
        report true "Radarr Root-Folder angelegt: /data/media/movies."
    else
        report false "Radarr Root-Folder angelegt: /data/media/movies"
    fi
else
    echo -e "  ${GREEN}✓ Radarr Root-Folder bereits vorhanden: /data/media/movies${NC}"
fi

# 3.5 NETZWERK-ERKENNUNG (GLUETUN VS. DOCKER-BRIDGE)
USE_GLUETUN=false
if grep -qE '^[[:space:]]+gluetun:[[:space:]]*$' "$COMPOSE_FILE" 2>/dev/null; then
    USE_GLUETUN=true
fi

if [ "$USE_GLUETUN" = true ]; then
    PROWLARR_URL_FOR_APPS="http://localhost:9696"
    SONARR_URL_FOR_PROWLARR="http://localhost:8989"
    RADARR_URL_FOR_PROWLARR="http://localhost:7878"
    DOWNLOADER_HOST_FOR_APPS="localhost"
else
    PROWLARR_URL_FOR_APPS="http://prowlarr:9696"
    SONARR_URL_FOR_PROWLARR="http://sonarr:8989"
    RADARR_URL_FOR_PROWLARR="http://radarr:7878"
    DOWNLOADER_HOST_FOR_APPS="${DOWNLOADER_TYPE}"
fi

# 4.0 APPS IN PROWLARR REGISTRIEREN
echo -e "\n${CYAN}▶ Verknüpfe Sonarr & Radarr mit Prowlarr...${NC}"

EXISTING_PROWLARR_APPS=$(curl -s -H "X-Api-Key: $PROWLARR_KEY" "http://localhost:${PORT_PROWLARR}/api/v1/applications" 2>/dev/null || true)

# Sonarr in Prowlarr
if [[ "$EXISTING_PROWLARR_APPS" != *"Sonarr"* ]]; then
    SONARR_PAYLOAD=$(cat <<EOF
{
  "name": "Sonarr",
  "syncLevel": "fullSync",
  "enable": true,
  "implementation": "Sonarr",
  "implementationName": "Sonarr",
  "configContract": "SonarrSettings",
  "fields": [
    {"name": "prowlarrUrl", "value": "${PROWLARR_URL_FOR_APPS}"},
    {"name": "baseUrl", "value": "${SONARR_URL_FOR_PROWLARR}"},
    {"name": "apiKey", "value": "${SONARR_KEY}"},
    {"name": "syncCategories", "value": [5000, 5010, 5020, 5030, 5040, 5045, 5050, 5070, 5080, 5090, 5100, 105100]},
    {"name": "animeSyncCategories", "value": [5070]},
    {"name": "syncAnimeStandardFormatSearch", "value": true},
    {"name": "syncRejectBlocklistedTorrentHashesWhileGrabbing", "value": false}
  ]
}
EOF
)
    if api_post "http://localhost:${PORT_PROWLARR}/api/v1/applications" "$PROWLARR_KEY" "$SONARR_PAYLOAD"; then
        report true "Sonarr erfolgreich in Prowlarr eingebunden (fullSync)."
    else
        report false "Sonarr erfolgreich in Prowlarr eingebunden (fullSync)"
    fi
else
    echo -e "  ${GREEN}✓ Sonarr bereits in Prowlarr vorhanden.${NC}"
fi

# Radarr in Prowlarr
if [[ "$EXISTING_PROWLARR_APPS" != *"Radarr"* ]]; then
    RADARR_PAYLOAD=$(cat <<EOF
{
  "name": "Radarr",
  "syncLevel": "fullSync",
  "enable": true,
  "implementation": "Radarr",
  "implementationName": "Radarr",
  "configContract": "RadarrSettings",
  "fields": [
    {"name": "prowlarrUrl", "value": "${PROWLARR_URL_FOR_APPS}"},
    {"name": "baseUrl", "value": "${RADARR_URL_FOR_PROWLARR}"},
    {"name": "apiKey", "value": "${RADARR_KEY}"},
    {"name": "syncCategories", "value": [2000, 2010, 2020, 2030, 2040, 2045, 2050, 2060, 2070, 2080, 2090, 2100, 102100]},
    {"name": "syncRejectBlocklistedTorrentHashesWhileGrabbing", "value": false}
  ]
}
EOF
)
    if api_post "http://localhost:${PORT_PROWLARR}/api/v1/applications" "$PROWLARR_KEY" "$RADARR_PAYLOAD"; then
        report true "Radarr erfolgreich in Prowlarr eingebunden (fullSync)."
    else
        report false "Radarr erfolgreich in Prowlarr eingebunden (fullSync)"
    fi
else
    echo -e "  ${GREEN}✓ Radarr bereits in Prowlarr vorhanden.${NC}"
fi

# 5.0 DOWNLOAD CLIENT IN SONARR & RADARR ANBINDEN
echo -e "\n${CYAN}▶ Binde Downloader an Sonarr & Radarr an...${NC}"

if [ "$DOWNLOADER_TYPE" = "nzbget" ]; then
    wait_for_api "NZBGet" "$PORT_NZBGET" "" || true
    NZBGET_CONF="$CONFIG_DIR/nzbget/nzbget.conf"
    for _ in {1..30}; do
        [ -f "$NZBGET_CONF" ] && break
        sleep 2
    done
    if [ -f "$NZBGET_CONF" ] && ! grep -qE '^MainDir=/data/usenet$' "$NZBGET_CONF"; then
        SED_CMD="sed"
        [ -w "$NZBGET_CONF" ] || SED_CMD="sudo sed"
        $SED_CMD -i \
            -e 's|^MainDir=.*|MainDir=/data/usenet|' \
            -e 's|^DestDir=.*|DestDir=${MainDir}/complete|' \
            -e 's|^InterDir=.*|InterDir=${MainDir}/incomplete|' \
            -e 's|^Category1\.Name=Movies$|Category1.Name=movies|' \
            -e 's|^Category2\.Name=Series$|Category2.Name=tv|' \
            "$NZBGET_CONF"
        restart_service nzbget
        wait_for_api "NZBGet" "$PORT_NZBGET" "" || true
        echo -e "  ${GREEN}✓ NZBGet: TRaSH-Pfade (/data/usenet/complete & /data/usenet/incomplete) und Kategorien (movies, tv) gesetzt.${NC}"
    fi

    NZBGET_USER=$(grep -E "^ControlUsername=" "$CONFIG_DIR/nzbget/nzbget.conf" 2>/dev/null | cut -d= -f2- || true)
    NZBGET_PASS=$(grep -E "^ControlPassword=" "$CONFIG_DIR/nzbget/nzbget.conf" 2>/dev/null | cut -d= -f2- || true)
    NZBGET_USER=$(json_escape "${NZBGET_USER:-nzbget}")
    NZBGET_PASS=$(json_escape "${NZBGET_PASS:-tegbzn6789}")

    # Sonarr -> NZBGet (Kategorie: tv)
    EXISTING_SONARR_DC=$(curl -s -H "X-Api-Key: $SONARR_KEY" "http://localhost:${PORT_SONARR}/api/v3/downloadclient" 2>/dev/null || true)
    if [[ "$EXISTING_SONARR_DC" != *"NZBGet"* ]]; then
        NZBGET_SONARR_PAYLOAD=$(cat <<EOF
{
  "name": "NZBGet",
  "enable": true,
  "protocol": "usenet",
  "priority": 1,
  "implementation": "Nzbget",
  "implementationName": "NZBGet",
  "configContract": "NzbgetSettings",
  "fields": [
    {"name": "host", "value": "${DOWNLOADER_HOST_FOR_APPS}"},
    {"name": "port", "value": 6789},
    {"name": "useSsl", "value": false},
    {"name": "username", "value": "${NZBGET_USER}"},
    {"name": "password", "value": "${NZBGET_PASS}"},
    {"name": "tvCategory", "value": "tv"}
  ]
}
EOF
)
        if api_post "http://localhost:${PORT_SONARR}/api/v3/downloadclient" "$SONARR_KEY" "$NZBGET_SONARR_PAYLOAD"; then
            report true "NZBGet als Download-Client in Sonarr registriert."
        else
            report false "NZBGet als Download-Client in Sonarr registriert"
        fi
    else
        echo -e "  ${GREEN}✓ NZBGet bereits in Sonarr registriert.${NC}"
    fi

    # Radarr -> NZBGet (Kategorie: movies)
    EXISTING_RADARR_DC=$(curl -s -H "X-Api-Key: $RADARR_KEY" "http://localhost:${PORT_RADARR}/api/v3/downloadclient" 2>/dev/null || true)
    if [[ "$EXISTING_RADARR_DC" != *"NZBGet"* ]]; then
        NZBGET_RADARR_PAYLOAD=$(cat <<EOF
{
  "name": "NZBGet",
  "enable": true,
  "protocol": "usenet",
  "priority": 1,
  "implementation": "Nzbget",
  "implementationName": "NZBGet",
  "configContract": "NzbgetSettings",
  "fields": [
    {"name": "host", "value": "${DOWNLOADER_HOST_FOR_APPS}"},
    {"name": "port", "value": 6789},
    {"name": "useSsl", "value": false},
    {"name": "username", "value": "${NZBGET_USER}"},
    {"name": "password", "value": "${NZBGET_PASS}"},
    {"name": "movieCategory", "value": "movies"}
  ]
}
EOF
)
        if api_post "http://localhost:${PORT_RADARR}/api/v3/downloadclient" "$RADARR_KEY" "$NZBGET_RADARR_PAYLOAD"; then
            report true "NZBGet als Download-Client in Radarr registriert."
        else
            report false "NZBGet als Download-Client in Radarr registriert"
        fi
    else
        echo -e "  ${GREEN}✓ NZBGet bereits in Radarr registriert.${NC}"
    fi

elif [ "$DOWNLOADER_TYPE" = "sabnzbd" ]; then
    wait_for_api "SABnzbd" "$PORT_SABNZBD" "" || true
    SAB_API_KEY=""
    for _ in {1..30}; do
        SAB_API_KEY=$(grep -E "^api_key" "$CONFIG_DIR/sabnzbd/sabnzbd.ini" 2>/dev/null | awk -F'=' '{gsub(/[ \t]/, "", $2); print $2}' || true)
        [ -n "$SAB_API_KEY" ] && break
        sleep 2
    done
    
    if [ -n "$SAB_API_KEY" ]; then
        # Host-Whitelist ergänzen (bestehende Einträge bleiben erhalten)
        SAB_WL_CURRENT=$(curl -s "http://localhost:${PORT_SABNZBD}/api?mode=get_config&section=misc&keyword=host_whitelist&output=json&apikey=${SAB_API_KEY}" 2>/dev/null \
            | python3 -c 'import sys,json
def find(o):
    if isinstance(o, dict):
        for k, v in o.items():
            if k == "host_whitelist":
                return v
            r = find(v)
            if r is not None:
                return r
    elif isinstance(o, list):
        for v in o:
            r = find(v)
            if r is not None:
                return r
try:
    v = find(json.load(sys.stdin)) or ""
    print(",".join(v) if isinstance(v, list) else v)
except Exception:
    pass' 2>/dev/null || true)
        SAB_WL_ADD="sabnzbd,gluetun,localhost,127.0.0.1,$(hostname 2>/dev/null || true),$(hostname -f 2>/dev/null || true)"
        if command -v tailscale &>/dev/null; then
            TS_DNS=$(tailscale status --json 2>/dev/null | python3 -c 'import sys,json; print(json.load(sys.stdin)["Self"]["DNSName"].rstrip("."))' 2>/dev/null || true)
            [ -n "$TS_DNS" ] && SAB_WL_ADD="${SAB_WL_ADD},${TS_DNS}"
        fi
        SAB_WL=$(echo "${SAB_WL_CURRENT},${SAB_WL_ADD}" | tr ',' '\n' | tr -d ' ' | awk 'NF && !seen[tolower($0)]++' | paste -sd, -)
        curl -s "http://localhost:${PORT_SABNZBD}/api?mode=set_config&section=misc&keyword=host_whitelist&value=${SAB_WL}&apikey=${SAB_API_KEY}" >/dev/null 2>&1 || true
        # Kategorien anlegen bzw. Ordner setzen (SABnzbd kennt kein 'add_category' – nur set_config/categories)
        curl -s "http://localhost:${PORT_SABNZBD}/api?mode=set_config&section=categories&keyword=tv&dir=tv&apikey=${SAB_API_KEY}" >/dev/null 2>&1 || true
        curl -s "http://localhost:${PORT_SABNZBD}/api?mode=set_config&section=categories&keyword=movies&dir=movies&apikey=${SAB_API_KEY}" >/dev/null 2>&1 || true
        curl -s "http://localhost:${PORT_SABNZBD}/api?mode=set_config&section=misc&keyword=complete_dir&value=/data/usenet/complete&apikey=${SAB_API_KEY}" >/dev/null 2>&1 || true
        curl -s "http://localhost:${PORT_SABNZBD}/api?mode=set_config&section=misc&keyword=download_dir&value=/data/usenet/incomplete&apikey=${SAB_API_KEY}" >/dev/null 2>&1 || true
        curl -s "http://localhost:${PORT_SABNZBD}/api?mode=save_config&apikey=${SAB_API_KEY}" >/dev/null 2>&1 || true
        echo -e "  ${GREEN}✓ SABnzbd: Host-Whitelist (${SAB_WL}), TRaSH-Pfade (/data/usenet) & Kategorien (tv, movies) konfiguriert.${NC}"
    fi
    
    # Sonarr -> SABnzbd (Kategorie: tv)
    EXISTING_SONARR_DC=$(curl -s -H "X-Api-Key: $SONARR_KEY" "http://localhost:${PORT_SONARR}/api/v3/downloadclient" 2>/dev/null || true)
    if [[ "$EXISTING_SONARR_DC" != *"SABnzbd"* ]]; then
        SAB_SONARR_PAYLOAD=$(cat <<EOF
{
  "name": "SABnzbd",
  "enable": true,
  "protocol": "usenet",
  "priority": 1,
  "implementation": "Sabnzbd",
  "implementationName": "SABnzbd",
  "configContract": "SabnzbdSettings",
  "fields": [
    {"name": "host", "value": "${DOWNLOADER_HOST_FOR_APPS}"},
    {"name": "port", "value": 8080},
    {"name": "useSsl", "value": false},
    {"name": "apiKey", "value": "${SAB_API_KEY}"},
    {"name": "tvCategory", "value": "tv"}
  ]
}
EOF
)
        if api_post "http://localhost:${PORT_SONARR}/api/v3/downloadclient" "$SONARR_KEY" "$SAB_SONARR_PAYLOAD"; then
            report true "SABnzbd als Download-Client in Sonarr registriert."
        else
            report false "SABnzbd als Download-Client in Sonarr registriert"
        fi
    else
        echo -e "  ${GREEN}✓ SABnzbd bereits in Sonarr registriert.${NC}"
    fi

    # Radarr -> SABnzbd (Kategorie: movies)
    EXISTING_RADARR_DC=$(curl -s -H "X-Api-Key: $RADARR_KEY" "http://localhost:${PORT_RADARR}/api/v3/downloadclient" 2>/dev/null || true)
    if [[ "$EXISTING_RADARR_DC" != *"SABnzbd"* ]]; then
        SAB_RADARR_PAYLOAD=$(cat <<EOF
{
  "name": "SABnzbd",
  "enable": true,
  "protocol": "usenet",
  "priority": 1,
  "implementation": "Sabnzbd",
  "implementationName": "SABnzbd",
  "configContract": "SabnzbdSettings",
  "fields": [
    {"name": "host", "value": "${DOWNLOADER_HOST_FOR_APPS}"},
    {"name": "port", "value": 8080},
    {"name": "useSsl", "value": false},
    {"name": "apiKey", "value": "${SAB_API_KEY}"},
    {"name": "movieCategory", "value": "movies"}
  ]
}
EOF
)
        if api_post "http://localhost:${PORT_RADARR}/api/v3/downloadclient" "$RADARR_KEY" "$SAB_RADARR_PAYLOAD"; then
            report true "SABnzbd als Download-Client in Radarr registriert."
        else
            report false "SABnzbd als Download-Client in Radarr registriert"
        fi
    else
        echo -e "  ${GREEN}✓ SABnzbd bereits in Radarr registriert.${NC}"
    fi
else
    echo -e "  ${YELLOW}Hinweis: Kein aktiver Downloader (nzbget/sabnzbd) im config-Ordner gefunden.${NC}"
fi

# 6.0 TRaSH-GUIDES NAMING SCHEMES & DACH CUSTOM FORMATS
echo -e "\n${CYAN}▶ Konfiguriere TRaSH-Guides Naming Schemes & DACH Custom Formats...${NC}"

if command -v python3 &>/dev/null; then
    if python3 - "$SONARR_KEY" "$RADARR_KEY" "$PORT_SONARR" "$PORT_RADARR" << 'PYEOF'
import sys
import json
import urllib.request

sonarr_key, radarr_key, sonarr_port, radarr_port = (sys.argv[1:5] + ["", "", "8989", "7878"][len(sys.argv[1:5]):])

GREEN, YELLOW, NC = "\033[0;32m", "\033[1;33m", "\033[0m"
WARNINGS = 0


def ok(msg):
    print(f"  {GREEN}✓ {msg}{NC}")


def warn(msg):
    global WARNINGS
    WARNINGS += 1
    print(f"  {YELLOW}⚠ {msg}{NC}")


def api_request(url, method="GET", data=None, key=""):
    headers = {"X-Api-Key": key, "Content-Type": "application/json"}
    encoded = json.dumps(data).encode("utf-8") if data is not None else None
    req = urllib.request.Request(url, data=encoded, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=15) as res:
            body = res.read()
            return json.loads(body) if body else {}
    except Exception:
        return None


# "German DL": DL/Dual zusammen mit German – aber NICHT das "DL" aus "WEB-DL"/"WEB.DL"
GERMAN_DL_REGEX = r"\b(German\b.*(?<!WEB[ ._-])(?<!WEB)\b(DL|Dual)|(?<!WEB[ ._-])(?<!WEB)\b(DL|Dual)\b.*\bGerman)\b"
REPACK_REGEX = r"\b(Repack\d?|Proper|Rerip)\b"

SCORES = {"German DL": 1500, "German": 1000, "Repack/Proper": 5}


def title_cf(name, regex, rename=True):
    return {
        "name": name,
        "includeCustomFormatWhenRenaming": rename,
        "specifications": [{
            "name": name,
            "implementation": "ReleaseTitleSpecification",
            "negate": False,
            "required": False,
            "fields": [{"name": "value", "value": regex}],
        }],
    }


GERMAN_CF = {
    "name": "German",
    "includeCustomFormatWhenRenaming": True,
    "specifications": [{
        "name": "German",
        "implementation": "LanguageSpecification",
        "negate": False,
        "required": False,
        "fields": [{"name": "value", "value": 4}],
    }],
}


def setup_app(app, base, key):
    # 1. Custom Formats anlegen bzw. aktualisieren ("German" wird nur angelegt, nicht überschrieben)
    cfs = api_request(f"{base}/api/v3/customformat", key=key)
    if not isinstance(cfs, list):
        warn(f"{app}: Custom Formats konnten nicht gelesen werden – übersprungen.")
        return
    by_name = {c.get("name"): c for c in cfs}
    wanted = [(title_cf("German DL", GERMAN_DL_REGEX), True),
              (GERMAN_CF, False),
              (title_cf("Repack/Proper", REPACK_REGEX, rename=False), True)]
    for cf, update in wanted:
        existing = by_name.get(cf["name"])
        if existing is None:
            res = api_request(f"{base}/api/v3/customformat", method="POST", data=cf, key=key)
            ok(f"{app}: Custom Format '{cf['name']}' angelegt.") if res else warn(f"{app}: Custom Format '{cf['name']}' konnte nicht angelegt werden.")
        elif update:
            cf = dict(cf, id=existing["id"])
            res = api_request(f"{base}/api/v3/customformat/{existing['id']}", method="PUT", data=cf, key=key)
            ok(f"{app}: Custom Format '{cf['name']}' aktualisiert.") if res else warn(f"{app}: Custom Format '{cf['name']}' konnte nicht aktualisiert werden.")
        else:
            ok(f"{app}: Custom Format '{cf['name']}' bereits vorhanden.")

    # 2. Scores in allen Qualitätsprofilen setzen
    profiles = api_request(f"{base}/api/v3/qualityprofile", key=key)
    if not isinstance(profiles, list):
        warn(f"{app}: Qualitätsprofile konnten nicht gelesen werden.")
        return
    failed = 0
    for p in profiles:
        for fi in p.get("formatItems", []):
            if fi.get("name") in SCORES:
                fi["score"] = SCORES[fi["name"]]
        p["upgradeAllowed"] = True
        p["cutoffFormatScore"] = 1500
        # Radarr: Profilsprache "Any", sonst lehnt Radarr deutsche Releases englischer Filme als falsche Sprache ab
        if app == "Radarr" and "language" in p:
            p["language"] = {"id": -1, "name": "Any"}
        if api_request(f"{base}/api/v3/qualityprofile/{p['id']}", method="PUT", data=p, key=key) is None:
            failed += 1
    if failed:
        warn(f"{app}: {failed} Qualitätsprofil(e) konnten nicht aktualisiert werden.")
    else:
        extra = ", Sprache 'Any'" if app == "Radarr" else ""
        ok(f"{app}: Qualitätsprofile mit DACH-Scoring versehen (German DL +1500, German +1000, Repack/Proper +5{extra}).")


# --- SONARR ---
if sonarr_key:
    base = f"http://localhost:{sonarr_port}"
    naming = api_request(f"{base}/api/v3/config/naming", key=sonarr_key)
    if isinstance(naming, dict) and "renameEpisodes" in naming:
        # TRaSH-Guides Naming (Jellyfin-Variante), Stand November 2026
        series = "{Series CleanTitleWithoutYear} {(Series Year)}"
        ep = "{[Custom Formats]}{[Quality Full]}{[Mediainfo AudioCodec}{ Mediainfo AudioChannels]}{[MediaInfo VideoDynamicRangeType]}{[Mediainfo VideoCodec]}{-Release Group}"
        anime_ep = "{[Custom Formats]}{[Quality Full]}{[Mediainfo AudioCodec}{ Mediainfo AudioChannels]}{MediaInfo AudioLanguages}{[MediaInfo VideoDynamicRangeType]}[{Mediainfo VideoCodec }{MediaInfo VideoBitDepth}bit]{-Release Group}"
        naming.update({
            "renameEpisodes": True,
            "replaceIllegalCharacters": True,
            "standardEpisodeFormat": series + " - S{season:00}E{episode:00} - {Episode CleanTitle:90} " + ep,
            "dailyEpisodeFormat": series + " - {Air-Date} - {Episode CleanTitle:90} " + ep,
            "animeEpisodeFormat": series + " - S{season:00}E{episode:00} - {absolute:000} - {Episode CleanTitle:90} " + anime_ep,
            # Jellyfin erkennt nur [tvdbid-...] im Ordnernamen (IMDb-IDs werden für Serien nicht unterstützt)
            "seriesFolderFormat": series + " [tvdbid-{TvdbId}]",
            "seasonFolderFormat": "Season {season:00}",
        })
        if api_request(f"{base}/api/v3/config/naming", method="PUT", data=naming, key=sonarr_key) is not None:
            ok("Sonarr: TRaSH Naming Scheme angewendet (Jellyfin-kompatible [tvdbid-…] Ordner).")
        else:
            warn("Sonarr: Naming Scheme konnte nicht gesetzt werden.")
    mm = api_request(f"{base}/api/v3/config/mediamanagement", key=sonarr_key)
    if isinstance(mm, dict) and "downloadPropersAndRepacks" in mm:
        mm["downloadPropersAndRepacks"] = "doNotPrefer"
        if api_request(f"{base}/api/v3/config/mediamanagement", method="PUT", data=mm, key=sonarr_key) is not None:
            ok("Sonarr: Propers & Repacks auf 'doNotPrefer' gesetzt (Bevorzugung über Custom Format 'Repack/Proper').")
    setup_app("Sonarr", base, sonarr_key)

# --- RADARR ---
if radarr_key:
    base = f"http://localhost:{radarr_port}"
    naming = api_request(f"{base}/api/v3/config/naming", key=radarr_key)
    if isinstance(naming, dict) and "renameMovies" in naming:
        naming.update({
            "renameMovies": True,
            "replaceIllegalCharacters": True,
            # TRaSH-Guides Naming (Jellyfin-Variante, inkl. Edition), Stand November 2026
            "standardMovieFormat": "{Movie CleanTitle} {(Release Year)} [imdbid-{ImdbId}] - {{Edition Tags}} {[MediaInfo 3D]}{[Custom Formats]}{[Quality Full]}{[Mediainfo AudioCodec}{ Mediainfo AudioChannels]}{[MediaInfo VideoDynamicRangeType]}{[Mediainfo VideoCodec]}{-Release Group}",
            # Jellyfin erkennt nur [imdbid-...] im Ordnernamen
            "movieFolderFormat": "{Movie CleanTitle} ({Release Year}) [imdbid-{ImdbId}]",
        })
        if api_request(f"{base}/api/v3/config/naming", method="PUT", data=naming, key=radarr_key) is not None:
            ok("Radarr: TRaSH Naming Scheme angewendet (Jellyfin-kompatible [imdbid-…] Ordner).")
        else:
            warn("Radarr: Naming Scheme konnte nicht gesetzt werden.")
    mm = api_request(f"{base}/api/v3/config/mediamanagement", key=radarr_key)
    if isinstance(mm, dict) and "downloadPropersAndRepacks" in mm:
        mm["downloadPropersAndRepacks"] = "doNotPrefer"
        if api_request(f"{base}/api/v3/config/mediamanagement", method="PUT", data=mm, key=radarr_key) is not None:
            ok("Radarr: Propers & Repacks auf 'doNotPrefer' gesetzt (Bevorzugung über Custom Format 'Repack/Proper').")
    setup_app("Radarr", base, radarr_key)

sys.exit(1 if WARNINGS else 0)
PYEOF
    then
        :
    else
        FAILURES=$((FAILURES + 1))
    fi
else
    echo -e "  ${YELLOW}Hinweis: python3 nicht gefunden – überspringe erweiterte Custom Formats & Profile-Scoring.${NC}"
fi

if [ "$FAILURES" -gt 0 ]; then
    echo -e "\n${YELLOW}${BOLD}⚠ FERTIG MIT ${FAILURES} FEHLER(N) – siehe Meldungen oben.${NC}"
    echo -e "Tipp: Laufen alle Container (docker compose ps)? Danach kannst du das Skript gefahrlos erneut ausführen – bereits Eingerichtetes wird übersprungen.\n"
    exit 1
fi

echo -e "\n${GREEN}${BOLD}🎉 FERTIG! ALLE MEDIEN-APPS WURDEN ERFOLGREICH VERKNÜPFT!${NC}"
echo -e "✓ Prowlarr synchronisiert Indexer an Sonarr & Radarr (fullSync)."
echo -e "✓ Root-Folder (/data/media) und Downloader-Kategorien sind eingerichtet."
echo -e "✓ TRaSH-Guides Naming Scheme & DACH Custom Formats (German DL +1500, German +1000, Repack/Proper +5) aktiv."
echo -e "✓ Sobald du in Prowlarr einen Indexer hinterlegst, ist dein Stack sofort einsatzbereit!\n"
