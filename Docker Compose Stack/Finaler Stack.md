# 8.0 Der komplette Docker-Stack

Hier findest du die vollständigen, harmonisierten `docker-compose.yml`-Vorlagen für deinen gesamten Usenet- und Medienserver-Stack. Du kannst frei wählen, ob du den Stack abgesichert über ein VPN oder als schlanke Direktanbindung ohne VPN betreiben möchtest. **Standard** im Guide und im Installer ist die Direktanbindung (Variante B); das VPN ist optional.

> [!TIP]
> **Ausfallsicherheit & Saubere Konfiguration:**
> * **Integrierte Log-Rotation:** Alle Vorlagen nutzen einen wiederverwendbaren Logging-Block (`max-size: 10m`, `max-file: 3`), damit Docker-Logs deine Festplatte oder microSD-Karte niemals unbemerkt füllen können.
> * **Umgebungsvariablen (`.env`):** Du kannst die Vorlage `.env.example` nach `.env` kopieren (`cp .env.example .env`), um Benutzer-IDs (`PUID`/`PGID`), WebUI-Ports (`PORT_*`), Pfade (`CONFIG_DIR`/`DATA_DIR`) oder VPN-Keys zentral und sicher auszulagern – ohne Portkonflikte auf bestehenden Servern.
> * **Sicherheits-Fallback (`:-`):** Benutzer-IDs, Zeitzone, Pfade und Ports nutzen in den Vorlagen das Format `${VARIABLE:-standardwert}` (z. B. `"${PORT_SABNZBD:-8080}:8080"`). Wenn ein Eintrag in deiner `.env` fehlt, startet Docker Compose mit dem Standardwert, statt mit Fehlern abzubrechen. Nur die WireGuard-Zugangsdaten müssen zwingend in der `.env` stehen.
> * **VPN zuerst:** Alle Dienste hinter Gluetun warten per `condition: service_healthy`, bis der VPN-Tunnel steht.

### Schnellstart mit `.env`
```bash
# 1. Umgebungsvariablen anlegen und anpassen
cp .env.example .env
nano .env

# 2. Gewünschte Vorlage kopieren & Stack starten
cp docker-compose.novpn.example.yml docker-compose.yml  # Ohne VPN (Direktmodus – Standard)
# ODER: cp docker-compose.example.yml docker-compose.yml  # Mit VPN (Gluetun)
docker compose up -d
```

---

## Variante A: Mit VPN (Gluetun-Tunneling via WireGuard / OpenVPN)

Diese Variante leitet den gesamten Datenverkehr von SABnzbd/NZBGet und Prowlarr über den VPN-Tunnel von Gluetun.

```yaml
# Wiederverwendbarer Logging-Block gegen unbegrenzt volllaufende Festplatten
x-logging: &default-logging
  logging:
    driver: "json-file"
    options:
      max-size: "10m"
      max-file: "3"

services:
  gluetun:
    image: qmcgaw/gluetun:latest
    container_name: gluetun
    <<: *default-logging
    cap_add:
      - NET_ADMIN
    devices:
      - /dev/net/tun:/dev/net/tun
    environment:
      # --- VPN Konfiguration ---
      - VPN_SERVICE_PROVIDER=${VPN_SERVICE_PROVIDER:-mullvad} # z. B. mullvad, protonvpn, ivpn, custom
      - VPN_TYPE=${VPN_TYPE:-wireguard} # wireguard oder openvpn
      - WIREGUARD_PRIVATE_KEY=${WIREGUARD_PRIVATE_KEY}
      - WIREGUARD_ADDRESSES=${WIREGUARD_ADDRESSES} # Deine WireGuard-IP
      - SERVER_COUNTRIES=${SERVER_COUNTRIES:-Netherlands}
      - FIREWALL_OUTBOUND_SUBNETS=${FIREWALL_OUTBOUND_SUBNETS:-192.168.178.0/24} # Ausgehend: Container hinter Gluetun dürfen Geräte im Heimnetz erreichen (Tailscale-Geräte: ,100.64.0.0/10 ergänzen)
      - TZ=${TZ:-Europe/Berlin}
      - PUID=${PUID:-1000} # Deine PUID
      - PGID=${PGID:-1000} # Deine PGID
    ports:
      - "${PORT_SABNZBD:-8080}:8080" # SABnzbd WebUI
      - "${PORT_NZBGET:-6789}:6789" # NZBGet WebUI (falls genutzt)
      - "${PORT_RADARR:-7878}:7878" # Radarr WebUI & API
      - "${PORT_SONARR:-8989}:8989" # Sonarr WebUI & API
      - "${PORT_PROWLARR:-9696}:9696" # Prowlarr WebUI & API
    volumes:
      - ${CONFIG_DIR:-./config}/gluetun:/gluetun
    restart: unless-stopped

  # --- Usenet Downloader (Wähle SABnzbd ODER NZBGet) ---

  sabnzbd:
    image: lscr.io/linuxserver/sabnzbd:latest
    container_name: sabnzbd
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/sabnzbd:/config
      - ${DATA_DIR:-./data}:/data
    restart: unless-stopped
    depends_on:
      gluetun:
        condition: service_healthy
    network_mode: "service:gluetun"

  # nzbget:
  #   image: lscr.io/linuxserver/nzbget:latest
  #   container_name: nzbget
  #   <<: *default-logging
  #   environment:
  #     - PUID=${PUID:-1000}
  #     - PGID=${PGID:-1000}
  #     - TZ=${TZ:-Europe/Berlin}
  #   volumes:
  #     - ${CONFIG_DIR:-./config}/nzbget:/config
  #     - ${DATA_DIR:-./data}:/data
  #   restart: unless-stopped
  #   depends_on:
  #     gluetun:
  #       condition: service_healthy
  #   network_mode: "service:gluetun"

  # --- Arr-Stack (Automatisierung & Indexer-Management) ---

  prowlarr:
    image: lscr.io/linuxserver/prowlarr:latest
    container_name: prowlarr
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/prowlarr:/config
    network_mode: "service:gluetun"
    depends_on:
      gluetun:
        condition: service_healthy
    restart: unless-stopped

  sonarr:
    image: lscr.io/linuxserver/sonarr:latest
    container_name: sonarr
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/sonarr:/config
      - ${DATA_DIR:-./data}:/data
    network_mode: "service:gluetun"
    depends_on:
      gluetun:
        condition: service_healthy
      sabnzbd: # oder nzbget
        condition: service_started
    restart: unless-stopped

  radarr:
    image: lscr.io/linuxserver/radarr:latest
    container_name: radarr
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/radarr:/config
      - ${DATA_DIR:-./data}:/data
    network_mode: "service:gluetun"
    depends_on:
      gluetun:
        condition: service_healthy
      sabnzbd: # oder nzbget
        condition: service_started
    restart: unless-stopped

  # --- Frontend (Streaming & Media Requests) ---

  jellyfin:
    image: lscr.io/linuxserver/jellyfin:latest
    container_name: jellyfin
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/jellyfin:/config
      - ${DATA_DIR:-./data}/media:/data/media
    # Optional für Intel QuickSync Hardware-Transcoding:
    # devices:
    #   - /dev/dri:/dev/dri
    # group_add:
    #   - "107" # GID der Gruppe 'render' auf dem Host (getent group render | cut -d: -f3)
    ports:
      - "${PORT_JELLYFIN:-8096}:8096"
    restart: unless-stopped

  seerr:
    image: ghcr.io/seerr-team/seerr:latest
    container_name: seerr
    user: "${PUID:-1000}:${PGID:-1000}" # Seerr mit deinem Benutzer ausführen (Schreibrechte auf ./config/seerr)
    <<: *default-logging
    init: true
    environment:
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/seerr:/app/config
    ports:
      - "${PORT_SEERR:-5055}:5055"
    depends_on:
      - radarr
      - sonarr
      - gluetun
    restart: unless-stopped
```

---

## Variante B: Ohne VPN (Direkte Verbindung via SSL/TLS)

Diese Variante verzichtet komplett auf Gluetun. Alle Downloads erfolgen direkt und nativ über Port 563 (TLS-verschlüsselt zum Server deines Providers – SSL/TLS im Downloader aktivieren). Jeder Dienst bindet seine Ports direkt an das Hostsystem.

```yaml
# Wiederverwendbarer Logging-Block gegen unbegrenzt volllaufende Festplatten
x-logging: &default-logging
  logging:
    driver: "json-file"
    options:
      max-size: "10m"
      max-file: "3"

services:
  # --- Usenet Downloader (Wähle SABnzbd ODER NZBGet) ---

  sabnzbd:
    image: lscr.io/linuxserver/sabnzbd:latest
    container_name: sabnzbd
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/sabnzbd:/config
      - ${DATA_DIR:-./data}:/data
    ports:
      - "${PORT_SABNZBD:-8080}:8080"
    restart: unless-stopped

  # nzbget:
  #   image: lscr.io/linuxserver/nzbget:latest
  #   container_name: nzbget
  #   <<: *default-logging
  #   environment:
  #     - PUID=${PUID:-1000}
  #     - PGID=${PGID:-1000}
  #     - TZ=${TZ:-Europe/Berlin}
  #   volumes:
  #     - ${CONFIG_DIR:-./config}/nzbget:/config
  #     - ${DATA_DIR:-./data}:/data
  #   ports:
  #     - "${PORT_NZBGET:-6789}:6789"
  #   restart: unless-stopped

  # --- Arr-Stack (Automatisierung & Indexer-Management) ---

  prowlarr:
    image: lscr.io/linuxserver/prowlarr:latest
    container_name: prowlarr
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/prowlarr:/config
    ports:
      - "${PORT_PROWLARR:-9696}:9696"
    restart: unless-stopped

  sonarr:
    image: lscr.io/linuxserver/sonarr:latest
    container_name: sonarr
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/sonarr:/config
      - ${DATA_DIR:-./data}:/data
    ports:
      - "${PORT_SONARR:-8989}:8989"
    depends_on:
      - sabnzbd # oder nzbget
    restart: unless-stopped

  radarr:
    image: lscr.io/linuxserver/radarr:latest
    container_name: radarr
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/radarr:/config
      - ${DATA_DIR:-./data}:/data
    ports:
      - "${PORT_RADARR:-7878}:7878"
    depends_on:
      - sabnzbd # oder nzbget
    restart: unless-stopped

  # --- Frontend (Streaming & Media Requests) ---

  jellyfin:
    image: lscr.io/linuxserver/jellyfin:latest
    container_name: jellyfin
    <<: *default-logging
    environment:
      - PUID=${PUID:-1000}
      - PGID=${PGID:-1000}
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/jellyfin:/config
      - ${DATA_DIR:-./data}/media:/data/media
    # Optional für Intel QuickSync Hardware-Transcoding:
    # devices:
    #   - /dev/dri:/dev/dri
    # group_add:
    #   - "107" # GID der Gruppe 'render' auf dem Host
    ports:
      - "${PORT_JELLYFIN:-8096}:8096"
    restart: unless-stopped

  seerr:
    image: ghcr.io/seerr-team/seerr:latest
    container_name: seerr
    user: "${PUID:-1000}:${PGID:-1000}" # Seerr mit deinem Benutzer ausführen (Schreibrechte auf ./config/seerr)
    <<: *default-logging
    init: true
    environment:
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/seerr:/app/config
    ports:
      - "${PORT_SEERR:-5055}:5055"
    depends_on:
      - radarr
      - sonarr
    restart: unless-stopped
```

---

> **Hinweis zur TRaSH-Guides Speicherstruktur (`/data`):**
> Durch das einheitliche Mapping von `./data:/data` (bzw. deiner externen Festplatte nach `/data`) nutzen Downloader und Medien-Apps dasselbe Dateisystem.
> * **Downloads:** SABnzbd/NZBGet legt fertige Dateien unter `/data/usenet/complete` ab (temporär: `/data/usenet/incomplete`).
> * **Medien:** Sonarr importiert Serien nach `/data/media/tv`, Radarr Filme nach `/data/media/movies`, und Jellyfin streamt aus `/data/media`.
> * **Der entscheidende Vorteil:** Sonarr und Radarr verschieben fertige Dateien per **Instant Atomic Move (`rename()`) in Millisekunden** – komplett ohne doppelte Schreiblast oder lange Wartezeiten auf der Festplatte.

> **Hinweis zur internen Kommunikation & Port-Weiterleitung:**
> * **Port-Weiterleitung wie eine Weiche:** Wenn du z. B. `PORT_SABNZBD=8085` wählst, sagst du Docker: *„Empfange Anfragen von außen auf Port 8085 und leite sie intern an Port 8080 im Container weiter.“* So umgehst du Portkonflikte auf dem Host (z. B. wenn Port 8080 schon belegt ist) spielend leicht, während die Anwendung intern ganz normal auf Port 8080 arbeitet.
> * **Container-zu-Container:** Die interne Kommunikation bleibt davon völlig unberührt, da Dienste untereinander immer auf die standardisierten internen Ports zugreifen:
>   - **In Variante A (Mit Gluetun):** Da `sabnzbd`, `prowlarr`, `sonarr` und `radarr` über das Gluetun-Netzwerk laufen (`network_mode: "service:gluetun"`), kommunizieren sie untereinander per `127.0.0.1` (localhost). Dienste außerhalb wie `seerr` erreichen Sonarr und Radarr über den Hostnamen **`gluetun`** (z. B. `http://gluetun:7878`).
>   - **In Variante B (Ohne VPN):** Alle Dienste laufen im gemeinsamen Docker-Bridge-Netzwerk und erreichen sich direkt über ihre Containernamen (z. B. `http://sonarr:8989`, `http://radarr:7878`, `http://prowlarr:9696`, `http://sabnzbd:8080`).

---

## 8.1 Wartung, Updates & Backup

Ein Docker-Stack ist extrem stabil und pflegeleicht. Dennoch erscheinen regelmäßig Updates für Sonarr, Radarr, Jellyfin und Co., die neue Funktionen, Performance-Verbesserungen und Sicherheits-Patches liefern.

### Stack aktualisieren (in 3 einfachen Schritten)

Wechsle in das Verzeichnis deines Stacks und führe folgende Befehle aus:

```bash
cd ~/usenet-kompass # bzw. dein Installationsverzeichnis

# 1. Neueste Image-Versionen aller Dienste herunterladen
docker compose pull

# 2. Container mit den neuen Images im Hintergrund neu erstellen
docker compose up -d --remove-orphans

# 3. Alte, nicht mehr genutzte Image-Schichten von der Festplatte löschen
docker image prune -f
```

> [!NOTE]
> **Bleiben meine Daten und Konfigurationen beim Update erhalten?**
> **Ja, zu 100%!** Alle deine Einstellungen, API-Keys und Datenbanken liegen außerhalb der Container im Ordner `./config`, und deine Mediendateien im Ordner `./data`. Docker aktualisiert lediglich den Programmcode innerhalb des Containers – deine Daten bleiben vollständig unberührt.

### Nützliche Verwaltungsbefehle

* **Stack sauber stoppen:** `docker compose down`
* **Stack neu starten:** `docker compose restart`
* **Live-Logs eines Dienstes beobachten:** `docker compose logs -f sonarr` (oder `sabnzbd`, `gluetun`, `jellyfin`)
* **Status aller Container prüfen:** `docker compose ps`

### Datensicherung (Backup)

Für ein Backup deiner **Konfiguration** (Einstellungen, API-Keys, Datenbanken, Jellyfin-Benutzer und Wiedergabestände) sicherst du den Ordner `config/` sowie deine `.env` und `docker-compose.yml`. **Wichtig:** Stoppe den Stack vorher – Sonarr, Radarr, Prowlarr, Jellyfin und Seerr nutzen SQLite-Datenbanken, die während des Betriebs beschrieben werden. Ein Archiv im laufenden Betrieb kann beschädigte Datenbanken enthalten.

```bash
# 1. Stack anhalten, damit alle Datenbanken konsistent auf der Platte liegen
docker compose stop

# 2. Archiv aller Einstellungen und Datenbanken erstellen
#    (sudo, da einige Dateien in config/ den Containern gehören).
#    Jellyfins Cache und temporäre Transkodier-Dateien werden ausgelassen – sie entstehen neu
#    und können sonst viele Gigabyte groß werden.
sudo tar -czf usenet-kompass-backup-$(date +%F).tar.gz \
  --exclude='config/jellyfin/cache' \
  --exclude='config/jellyfin/data/transcodes' \
  config/ .env docker-compose.yml

# 3. Stack wieder starten
docker compose start
```

> [!NOTE]
> **Deine Mediendateien sind darin nicht enthalten.** Filme und Serien unter `data/` sichern sich wegen ihrer Größe nicht sinnvoll per `tar` – nutze dafür eine separate Festplatte, ein NAS oder `rsync`. Sonarr und Radarr legen zusätzlich automatisch wöchentliche Backups ihrer Datenbank unter `config/<app>/Backups` an.

Im Falle einer Server-Neuinstallation oder eines Hardware-Wechsels entpackst du dieses Archiv auf dem neuen System (`sudo tar -xzf …`), stellst deine Mediendateien unter demselben Pfad bereit und startest den Stack mit `docker compose up -d` – Konfiguration, Bibliothek und Wiedergabestände sind danach wie zuvor einsatzbereit.

---

| Vorheriges Kapitel | Inhaltsverzeichnis | Nächstes Kapitel |
| :--- | :---: | ---: |
| [**7.0 Frontend**](../Frontend/Jellyfin%20und%20Seerr.md) | [**Inhaltsverzeichnis**](../README.md#inhaltsverzeichnis) | [**9.0 FAQ & Troubleshooting**](../FAQ/FAQ.md) |