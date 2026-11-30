# 7.0 Jellyfin & Seerr: Das Frontend deiner Mediathek

## Jellyfin vs. Plex vs. Emby: Warum diese Wahl?

Als Medienserver gibt es drei bekannte Hauptlösungen: das weit verbreitete **Plex**, das quelloffene **Jellyfin** und das Freemium-Modell **Emby**. Für unser privates, selbstgehostetes Setup ist Jellyfin die beste Wahl:

* **100 % Open Source & kostenlos:** Alle Funktionen (Hardware-Transkodierung, Apps, Multi-User) sind ohne Paywall oder Abonnement frei verfügbar.
* **Volle Privatsphäre & Kontrolle:** Keine Abhängigkeit von externen Servern oder Cloud-Authentifizierungen.
* **Perfekt für Tailscale:** Jellyfin streamt über deinen privaten Tailscale-Tunnel auf deine mobilen Endgeräte – ohne Jellyfin ins Internet zu öffnen. Für ruckelfreie Streams von unterwegs siehe die optionale UDP-Weiterleitung in [Kapitel 4.3](../Docker%20Compose%20Stack/VPNs.md#performance-tuning-derp-relays-umgehen-für-direct-play-in-jellyfin).

---

## 7.1 Jellyfin zum Docker-Stack hinzufügen

Füge den folgenden Codeblock in deine `docker-compose.yml` ein:

```yaml
  jellyfin:
    image: lscr.io/linuxserver/jellyfin:latest
    container_name: jellyfin
    environment:
      - PUID=${PUID:-1000} # aus der .env (id -u)
      - PGID=${PGID:-1000} # aus der .env (id -g)
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/jellyfin:/config
      - ${DATA_DIR:-./data}/media:/data/media
    # Optional für Intel QuickSync Hardware-Transcoding:
    # devices:
    #   - /dev/dri:/dev/dri
    # group_add:
    #   - "107" # GID der Gruppe 'render' auf dem Host (siehe Anleitung unten)
    ports:
      - "${PORT_JELLYFIN:-8096}:8096"
    restart: unless-stopped
```

> **Wichtiger Hinweis zu den Pfaden (TRaSH-Guides):** Wir binden `./data/media:/data/media` ein. Damit greift Jellyfin direkt auf die von Sonarr und Radarr einsortierten Filme (`/data/media/movies`) und Serien (`/data/media/tv`) zu.

#### Optional: Hardware-Transcoding mit Intel QuickSync (QSV) aktivieren

Wenn du einen Mini-PC mit Intel-Prozessor (z. B. Intel N100 oder Core-i) nutzt, kann Jellyfin Videos extrem stromsparend über die integrierte Grafikeinheit transkodieren. Damit der Container mit deinem Benutzer (`PUID=1000`) auf die GPU zugreifen darf, benötigt er Zugriff auf die Gruppe `render`:

1. **Gruppen-ID (GID) auf deinem Host ermitteln:**
   ```bash
   getent group render | cut -d: -f3
   # Falls 'render' keine Ausgabe liefert, alternativ 'video' prüfen:
   getent group video | cut -d: -f3
   ```
2. Trage die ausgegebene Zahl (z. B. `107`) bei `group_add` ein und aktiviere `devices` sowie `group_add` in der `docker-compose.yml`.
3. In Jellyfin unter **Dashboard > Wiedergabe > Transkodierung** wählst du als Hardwarebeschleunigung **Intel QuickSync (QSV)** aus.

---

### Jellyfin konfigurieren

1. **Webinterface aufrufen:** Öffne `http://<deine-tailscale-ip>:8096` oder `http://deine-server-ip:8096` im Browser.
2. **Einrichtungsassistent:** Erstelle deinen Admin-Benutzer und wähle die Sprache.
3. **Mediatheken anlegen:**
   * **Filme:** Ordner `/data/media/movies` auswählen.
   * **Serien:** Ordner `/data/media/tv` auswählen.
   * **Deutsche Metadaten:** Setze in beiden Bibliotheken **Bevorzugte Sprache für Metadaten** auf **Deutsch** und **Land/Region** auf **Deutschland** (bzw. Österreich/Schweiz). Dann erscheinen Titel, Beschreibungen, Poster und Altersfreigaben (FSK) auf Deutsch.
4. **Fertig:** Jellyfin lädt nun automatisch Filmplakate, Beschreibungen und Metadaten herunter.

> [!TIP]
> **Nachträglich umstellen:** Die Spracheinstellung findest du später unter **Dashboard > Bibliotheken > (Bibliothek) > Verwalten**. Danach die Bibliothek mit **Metadaten aktualisieren > Alle Metadaten ersetzen** neu einlesen.

---

### 7.1.1 Die besten Jellyfin-Clients & Playback-Tipps (Direct Play garantieren)

Die Wahl des richtigen Abspiel-Clients entscheidet maßgeblich darüber, ob dein Server entspannt im **Direct Play** läuft oder unter Volllast transkodieren muss. Integrierte Smart-TV-Apps (LG webOS, Samsung Tizen) sind oft durch limitierte TV-Chipsätze eingeschränkt. Mit den richtigen dedizierten Clients holst du das Maximum heraus:

| Plattform | Empfohlene Clients | Besonderheiten |
| :--- | :--- | :--- |
| **Plattformübergreifend (iOS, Android, TV, Desktop)** | **[Moonfin](https://moonfin.io)** *(Design-Tipp)* | Äußerst schicker, moderner Open-Source-Client mit moderner UI, dynamischen Layouts, Multi-Server-Support und nativer Seerr-Anfrage-Integration. Verfügbar für Android, Android TV/Fire TV, iOS, Smart-TVs und Desktop. |
| **Apple (Apple TV 4K, iPad, iPhone)** | **[Infuse](https://firecore.com/infuse)** *(kostenpflichtig)*, **Swiftfin** | **Infuse** (Abo bzw. Einmalkauf „Infuse Pro“ für den vollen Funktionsumfang): eigene Rendering-Engine, spielt fast jedes Dolby Vision Profil, PGS-Untertitel und TrueHD/DTS nativ in Direct Play ohne Transcoding ab. **Swiftfin** ist der moderne, native Open-Source-Client. |
| **Android TV / Fire TV Stick** | **[Wholphin](https://github.com/damontecres/Wholphin)**, offizielle TV-App | **Wholphin** ist ein extrem schneller, moderner Community-Client mit ExoPlayer/LibVLC-Engine, der native Untertitel und Direct Play hervorragend meistert. Die offizielle TV-App ist im Play Store und Amazon Appstore verfügbar. |
| **Android (Smartphone & Tablet)** | **[Findroid](https://github.com/jarnedemeulemeester/findroid)**, offizielle App | Nativer Kotlin-Client mit integriertem MPV-Player für butterweiches Abspielen aller Codecs. |
| **LG webOS & Samsung Tizen** | Offizielle Jellyfin-Apps, **[Moonfin](https://moonfin.io)** | Die offiziellen Apps sind in den jeweiligen TV-Stores verfügbar. Moonfin bietet eine optisch ansprechende Alternative. |
| **PC / Laptop (Windows, macOS, Linux)** | **[Jellyfin Desktop](https://github.com/jellyfin/jellyfin-desktop)** *(ehemals Jellyfin Media Player)* | Offizieller Desktop-Client (ab Version 2.0 umbenannt, basiert auf Qt 6). Nutzt den legendären `mpv`-Videoplayer im Hintergrund. Spielt ausnahmslos jede Datei, jeden Codec und jeden Untertitel direkt ab. |

> [!TIP]
> **Wiedergabe-Informationen prüfen (Der Live-Check):**
> Klicke während der Wiedergabe im Jellyfin-Player auf das **Zahnrad > Wiedergabe-Informationen** (oder Playback Data).
> * **Direct Play:** Alles perfekt – 0 % CPU-Last auf dem Server.
> * **Transkodierung:** Jellyfin zeigt dir hier den **exakten Grund** an (z. B. `Audio-Codec nicht unterstützt`, `Bitrate zu hoch` oder `Untertitel-Format erfordert Einbrennen`). So weißt du sofort, an welcher Stellschraube du drehen musst!

---

## Was ist Seerr?

**Seerr** (der moderne Nachfolger aus der Fusion von Overseerr und Jellyseerr) ist ein komfortables Medien-Anfrageportal mit schicker Netflix-ähnlicher Oberfläche. Es dient als Schnittstelle zwischen deinen Nutzern und deinem Download-Stack.

Anstatt manuell nach Film- oder Serientiteln gefragt zu werden, können Mitnutzer direkt in Seerr suchen, Trailer ansehen und mit einem Klick auf **„Anfragen“** den Download auslösen.

* **Automatisierung:** Neue Anfragen werden automatisch an Radarr (Filme) oder Sonarr (Serien) weitergereicht.
* **Statusanzeige:** Nutzer sehen direkt, ob ein Titel bereits vorhanden, angefragt oder gerade im Download ist.

---

## 7.2 Seerr zum Docker-Stack hinzufügen

Füge Seerr zu deiner `docker-compose.yml` hinzu:

```yaml
  seerr:
    image: ghcr.io/seerr-team/seerr:latest
    container_name: seerr
    user: "${PUID:-1000}:${PGID:-1000}" # Seerr mit deinem Benutzer ausführen (Schreibrechte auf ./config/seerr)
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
      # - gluetun # Nur einkommentieren, falls du das VPN-Setup mit Gluetun nutzt
    restart: unless-stopped
```

> [!IMPORTANT]
> **Dateirechte für Seerr:** Seerr kennt keine `PUID`/`PGID`-Variablen – das Image läuft standardmäßig als Benutzer `node` (UID `1000`). Die Zeile `user: "${PUID}:${PGID}"` startet Seerr stattdessen mit deinem Benutzer, damit es in `./config/seerr` schreiben darf. Ohne sie bricht Seerr bei einer PUID ungleich 1000 mit `EACCES: permission denied` ab.
> Lege den Ordner vor dem ersten Start an (`mkdir -p ./config/seerr`). Hattest du ihn früher auf `1000:1000` umgestellt, gib ihn an deinen Benutzer zurück:
> ```bash
> sudo chown -R "$(id -u):$(id -g)" ./config/seerr
> ```

Stack aktualisieren:

```bash
docker compose up -d
```

---

### Seerr konfigurieren

Öffne `http://<deine-tailscale-ip>:5055` (oder `http://<deine-server-ip>:5055`) im Browser und folge dem Einrichtungsassistenten:

#### Schritt 1: Mit Jellyfin verbinden
* Melde dich mit deinem Jellyfin-Konto an.
* **Jellyfin-URL:** `http://jellyfin:8096` (oder `http://<deine-server-ip>:8096`).
* Wähle die zu synchronisierenden Mediatheken aus und klicke auf **Weiter**.

#### Schritt 2: Radarr & Sonarr verbinden

> [!NOTE]
> **Wichtig für das Docker-Netzwerk (je nach gewähltem Modus):**
> * **Ohne VPN (Direkt-Modus / Standard):** Alle Dienste laufen im regulären Docker-Bridge-Netzwerk. Seerr erreicht die Apps direkt und sauber über deren Dienstnamen:
>   * Hostname für Radarr: **`radarr`**
>   * Hostname für Sonarr: **`sonarr`**
> * **Mit VPN (Gluetun-Tunneling):** Radarr und Sonarr teilen sich den Netzwerk-Stack von Gluetun (`network_mode: "service:gluetun"`). Externe Container im Docker-Netzwerk (wie Seerr) erreichen sie über den Hostnamen des VPN-Containers:
>   * Hostname für Radarr & Sonarr: **`gluetun`** (oder alternativ deine Server-IP)

Navigiere in Seerr zu **Einstellungen > Dienste** und füge deine Server hinzu:

* **Radarr (Filme):**
  * **Standardserver:** Aktivieren
  * **Servername:** `Radarr`
  * **Hostname / IP:** **`radarr`** *(ohne VPN)* bzw. **`gluetun`** *(mit VPN)* – oder deine Server-IP
  * **Port:** **`7878`**
  * **API Key:** Aus Radarr unter *Einstellungen > Allgemein > Sicherheit*.
  * Klicke jetzt auf **„Verbindung testen“** – erst danach lassen sich die folgenden Auswahlfelder befüllen.
  * **Qualitätsprofil** *(Pflichtfeld)*: z. B. `HD-1080p` bzw. das Profil, das du in [Kapitel 6.4](../Arr-Stack/Prowlarr%2C%20Sonarr%2C%20Radarr.md#64-deutsche-sprachprofile--custom-formats-trash-guides-scoring) mit den deutschen Custom Formats versehen hast.
  * **Stammordner:** `/data/media/movies`

* **Sonarr (Serien):**
  * **Standardserver:** Aktivieren
  * **Servername:** `Sonarr`
  * **Hostname / IP:** **`sonarr`** *(ohne VPN)* bzw. **`gluetun`** *(mit VPN)* – oder deine Server-IP
  * **Port:** **`8989`**
  * **API Key:** Aus Sonarr unter *Einstellungen > Allgemein > Sicherheit*.
  * Klicke jetzt auf **„Verbindung testen“** – erst danach lassen sich die folgenden Auswahlfelder befüllen.
  * **Qualitätsprofil** *(Pflichtfeld)*: z. B. `HD-1080p` bzw. das Profil, das du in [Kapitel 6.4](../Arr-Stack/Prowlarr%2C%20Sonarr%2C%20Radarr.md#64-deutsche-sprachprofile--custom-formats-trash-guides-scoring) mit den deutschen Custom Formats versehen hast.
  * **Stammordner:** `/data/media/tv`

#### Schritt 3: Fertigstellen
Sind Qualitätsprofil und Stammordner bei beiden Servern gewählt, klicke jeweils auf **„Speichern“**.

#### Schritt 4: Seerr auf Deutsch & DACH-Region einstellen
Unter **Einstellungen > Allgemein**:
* **Anzeigesprache:** Deutsch.
* **Region für „Entdecken“:** Deutschland (bzw. Österreich/Schweiz) – Trends, Kino- und Streaming-Starts sowie Altersfreigaben beziehen sich dann auf deine Region.
* **Sprache für „Entdecken“:** optional Deutsch, wenn du bevorzugt deutschsprachige Produktionen vorgeschlagen bekommen möchtest. Nun ist dein automatisierter Medien-Workflow komplett einsatzbereit!

---

| Vorheriges Kapitel | Inhaltsverzeichnis | Nächstes Kapitel |
| :--- | :---: | ---: |
| [**6.0 Arr-Stack**](../Arr-Stack/Prowlarr%2C%20Sonarr%2C%20Radarr.md) | [**Inhaltsverzeichnis**](../README.md#inhaltsverzeichnis) | [**8.0 Finaler Stack**](../Docker%20Compose%20Stack/Finaler%20Stack.md) |