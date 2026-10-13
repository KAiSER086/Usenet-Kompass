# 6.0 Prowlarr, Sonarr und Radarr

## 6.1 Was ist der "Arr"-Stack?

Die **"Arr"-Apps** (Prowlarr, Radarr, Sonarr etc.) bilden das automatische Kontrollzentrum deines privaten Medienservers. Sie eliminieren das fehleranfällige manuelle Suchen, Herunterladen, Entpacken und Einsortieren von Medien:

* **Prowlarr:** Der zentrale Proxy und Indexer-Manager. Du hinterlegst deine Usenet-Indexer (z. B. *Treasure-Maps*, *videothek.io*, *NewzBay*, *NZBGeek*, *DrunkenSlug*) nur ein einziges Mal in Prowlarr. Die App testet die Schnittstellen, überwacht API-Limits und synchronisiert die Such- und RSS-Feeds vollautomatisch mit Sonarr und Radarr.
* **Radarr:** Der spezialisierte Film-Manager. Radarr überwacht Wunschlisten, sucht anhand konfigurierter Qualitäts- und Sprachprofile nach Veröffentlichungen, übergibt NZB-Dateien an den Downloader (SABnzbd oder NZBGet) und importiert den fertigen Film nach Abschluss strukturiert in deine Mediathek.
* **Sonarr:** Der Serien-Manager. Identisch im Konzept zu Radarr, aber optimiert für die komplexe Episoden- und Staffel-Logik von TV-Serien, Daily Shows und Anime (inkl. Staffelpakete, automatische Umbenennung und Qualitäts-Upgrades bei besseren Releases).

---

## 6.2 Docker-Konfiguration & TRaSH-Volume-Struktur

Füge die folgenden Dienste zu deiner bestehenden `docker-compose.yml`-Datei hinzu:

```yaml
services:
  gluetun:
    # ... Deine bestehende Gluetun-Konfiguration
    # Hier stehen deine gemappten Ports (8080, 6789, 7878, 8989, 9696)
    
  sabnzbd: # oder nzbget
    # ... Deine bestehende Downloader-Konfiguration
    
  prowlarr:
    image: lscr.io/linuxserver/prowlarr:latest
    container_name: prowlarr
    environment:
      - PUID=${PUID:-1000} # aus der .env (id -u)
      - PGID=${PGID:-1000} # aus der .env (id -g)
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
    environment:
      - PUID=${PUID:-1000} # aus der .env (id -u)
      - PGID=${PGID:-1000} # aus der .env (id -g)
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
    environment:
      - PUID=${PUID:-1000} # aus der .env (id -u)
      - PGID=${PGID:-1000} # aus der .env (id -g)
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
```

---

### Das TRaSH-Guides Speicherprinzip: Instant Atomic Moves statt Slow Copy

Die Dateistruktur ist das technische Fundament eines performanten Stacks. Wir setzen konsequent auf den **TRaSH-Guides Standard**:

```text
/data/
├── usenet/
│   ├── incomplete/       <-- Temporäre Download-Fragmente (SABnzbd / NZBGet)
│   └── complete/         <-- Fertig entpackte Downloads
│       ├── movies/       <-- Download-Kategorie "movies" (Radarr)
│       └── tv/           <-- Download-Kategorie "tv" (Sonarr)
└── media/
    ├── movies/           <-- Radarr Root Folder & Jellyfin Filme
    └── tv/               <-- Sonarr Root Folder & Jellyfin Serien
```

> [!IMPORTANT]
> **Warum getrennte Mounts (`/downloads` & `/movies`) die Performance zerstören:**
> Werden Downloads und Mediathek als getrennte Docker-Volumes eingebunden (z. B. `- ./downloads:/downloads` und `- ./movies:/movies`), behandelt der Linux-Kernel sie als zwei physikalisch voneinander isolierte Dateisysteme.
> * **Der I/O-Flaschenhals (Slow Copy):** Ein Import über Dateisystemgrenzen hinweg (`EXDEV: cross-device link not permitted`) zwingt das System dazu, jeden 30-GB-Film **vollständig von A nach B zu lesen, neu zu schreiben und die Quelle danach zu löschen**. Auf HDDs, NAS-Laufwerken oder einem Raspberry Pi führt das zu 100 % Festplattenauslastung, Systemrucklern und langen Verzögerungen.
> * **Die Lösung (Instant Atomic Move):** Durch das einheitliche Root-Volume `- ./data:/data` liegen Downloads und Mediathek auf **demselben Dateisystem**. Sonarr und Radarr verschieben fertige Dateien via `rename()` in **Bruchteilen einer Millisekunde** (`Instant Move`). Es werden lediglich Zeiger im Dateisystem aktualisiert – ohne Festplattenabnutzung, ohne Schreibzeit und ohne CPU-Last.
> * *Hinweis zu Hardlinks:* Solltest du neben dem Usenet auch Torrents betreiben (wo Quelldateien zum Seeden erhalten bleiben müssen), funktionieren auch Hardlinks technisch **ausschließlich** innerhalb desselben Dateisystem-Mounts (`/data`).

Falls du eine externe Festplatte oder ein NAS-Verzeichnis nutzt (z. B. gemountet unter `/mnt/medien`), trage es in der `.env` als `DATA_DIR=/mnt/medien` ein. Das entspricht diesem Mapping:

```yaml
    volumes:
      - ${CONFIG_DIR:-./config}/sonarr:/config
      - /mnt/medien:/data
```

### Dateiberechtigungen auf dem Host setzen

Damit alle Container reibungslos schreiben dürfen:

```bash
# Zeigt PUID und PGID deines Host-Benutzers
id

# Rechte rekursiv zuweisen (1000 durch deine tatsächliche PUID/PGID ersetzen)
sudo chown -R 1000:1000 ./data

# Ordner 775, Dateien 664 (TRaSH-Empfehlung – Dateien werden nicht ausführbar)
sudo find ./data -type d -exec chmod 775 {} +
sudo find ./data -type f -exec chmod 664 {} +
```

---

## 6.3 "Arr"-Apps konfigurieren

> [!IMPORTANT]
> **Welche Adresse trage ich ein? (Mit oder ohne VPN)**
> Die folgenden Schritte nutzen `127.0.0.1` – das gilt **nur mit Gluetun**, weil dort alle Dienste denselben Netzwerk-Stack teilen. **Ohne VPN** sprechen sich die Container über ihre Dienstnamen an:
>
> | Verbindung | Mit VPN (Gluetun) | Ohne VPN (Direktmodus) |
> | :--- | :--- | :--- |
> | Prowlarr Server | `http://127.0.0.1:9696` | `http://prowlarr:9696` |
> | Sonarr Server | `http://127.0.0.1:8989` | `http://sonarr:8989` |
> | Radarr Server | `http://127.0.0.1:7878` | `http://radarr:7878` |
> | Downloader-Host | `127.0.0.1` | `sabnzbd` bzw. `nzbget` |

### 6.3.1 Prowlarr einrichten & DACH-Kategorien konfigurieren

Prowlarr fungiert als Schaltzentrale für alle Suchanfragen.

1. **Webinterface aufrufen:** Öffne `http://<deine-tailscale-ip>:9696` (oder deine Server-IP) im Browser und erstelle dein Admin-Konto.
2. **Download-Client verbinden:**
   * Gehe zu **Settings > Download Clients** und klicke auf **(+)**.
   * Wähle **SABnzbd** (Port `8080`) oder **NZBGet** (Port `6789`).
   * **Host:** `127.0.0.1` mit VPN (gemeinsames Gluetun-Netzwerk) bzw. `sabnzbd`/`nzbget` ohne VPN.
   * **API-Key:** Aus SABnzbd/NZBGet eintragen und speichern.
3. **Indexer hinzufügen:**
   * Navigiere zu **Indexers > (+)** und wähle deine Usenet-Indexer (z. B. *Treasure-Maps*, *NewzBay*, *NZBGeek*, *DrunkenSlug*).
   * Trage deine Zugangsdaten / API-Keys ein.

#### DACH-Spezifika: Newznab-Kategorien & Sync-Profile

In Prowlarr definieren die **Sync Categories**, welche Kategorien eines Indexers an Sonarr und Radarr weitergereicht werden. Das funktioniert wie eine globale Erlaubnisliste (Whitelist):

* **Treasure-Maps (TM):** Trennt deutsche und internationale Releases. Deutsche Filme liegen unter **`2100`** (`Movies - DE`), deutsche Serien unter **`5100`** (`TV - DE`). *(Hinweis: Ältere Foren-Posts nennen noch veraltete 6-stellige IDs wie `102100` – die offizielle TM-API nutzt heute `2100` und `5100`).*
* **Videothek.io:** Da hier ausschließlich deutschsprachige Medien gelistet sind, setzt der Indexer standardkonform auf das Newznab-Schema ohne Custom-Präfixe:
  * **Filme (`2000`):** Einschließlich `2030` (SD), `2040` (HD), `2045` (UHD), `2050` (BluRay), `2070` (DVD), `2080` (WEB-DL) und `2090` (x265).
  * **Serien (`5000`):** Einschließlich `5010` (WEB-DL), `5030` (SD), `5040` (HD), `5045` (UHD), `5070` (Anime), `5080` (Dokumentationen) und `5090` (x265).
  * **Audio (`3000`):** Einschließlich `3010` (MP3), `3040` (Lossless/FLAC) und `3030` (Hörbücher / Audiobooks).
* **Internationale Indexer (NZBGeek, DrunkenSlug):** Nutzen ebenfalls die Standard-IDs `2000` und `5000`.

**Sonarr- & Radarr-Synchronisation in Prowlarr einrichten:**
1. Gehe zu **Settings > Applications** und klicke auf **(+)**.
2. Wähle **Sonarr** bzw. **Radarr** aus:
   * **Prowlarr Server:** `http://127.0.0.1:9696`
   * **Sonarr/Radarr Server:** `http://127.0.0.1:8989` (Sonarr) bzw. `http://127.0.0.1:7878` (Radarr)
   * **API Key:** Aus der jeweiligen App unter *Settings > General > Security* kopieren.
3. **Sync Categories anpassen:**
   * **Für Radarr:** Wähle neben den Standard-Filmkategorien (`2000`, `2040`, `2045`, `2090` etc.) auch explizit **`2100`** (für Treasure-Maps DE) aus.
   * **Für Sonarr:** Wähle neben den Standard-Serienkategorien (`5000`, `5040`, `5045`, `5090` etc.) auch explizit **`5100`** (für Treasure-Maps DE) sowie `5070` (Anime) und `5080` (Dokumentationen) aus.
4. **Speichern:** Prowlarr synchronisiert nun alle Indexer mitsamt der korrekten DACH-Kategorien.  
   *(Tipp: Wenn du unser Skript `link-apps.sh` nutzt, hinterlegt das Skript diese Whitelist automatisch für alle Standard- und DACH-IDs – egal welche Indexer du später hinzufügst).*

---

### 6.3.2 Sonarr & Radarr einrichten

> [!TIP]
> #### Automatisches 10-Sekunden-Setup mit `link-apps.sh` (Empfohlen)
> Wenn du dir das manuelle Anlegen von Root-Ordnern, Download-Clients, API-Verknüpfungen und das mühsame Abtippen von Custom Formats sparen möchtest, nutze unser mitgeliefertes Automatisierungs-Skript:
> ```bash
> chmod +x link-apps.sh
> ./link-apps.sh
> ```
> **Was das Skript vollautomatisch für dich erledigt:**
> * Liest alle API-Keys (Sonarr, Radarr, Prowlarr, Downloader) direkt aus den Konfigurationsdateien aus.
> * Verknüpft Prowlarr mit Sonarr & Radarr (`fullSync` inklusive aller DACH-Kategorien).
> * Bindet SABnzbd/NZBGet inklusive korrekter Kategorien (`movies` / `tv`) in Sonarr & Radarr ein.
> * Hinterlegt die standardisierten Root-Ordner (`/data/media/movies` und `/data/media/tv`).
> * Richtet das TRaSH-Naming-Scheme (Jellyfin-kompatibel), deutsche Custom Formats (`German DL` +1500, `German` +1000, `Repack/Proper` +5) und in Radarr die Profilsprache `Any` ein.
> * Stellt bei NZBGet die Download-Pfade auf `/data/usenet` um und erkennt den Downloader anhand deiner `docker-compose.yml`.
>
> *(Wer die Konfiguration dennoch manuell Schritt für Schritt nachvollziehen möchte, folgt der Anleitung unten).*

* **Webinterfaces öffnen:**
  * **Sonarr:** `http://<deine-tailscale-ip>:8989`
  * **Radarr:** `http://<deine-tailscale-ip>:7878`

#### 1. Root-Ordner (Mediathek) hinterlegen
* Navigiere zu **Settings > Media Management**.
* Klicke ganz unten auf **Add Root Folder**:
  * In Sonarr: `/data/media/tv`
  * In Radarr: `/data/media/movies`

#### 2. Download-Client verbinden
* Gehe zu **Settings > Download Clients** und füge deinen Downloader hinzu:
  * **Typ:** SABnzbd (Port `8080`) oder NZBGet (Port `6789`).
  * **Host:** `127.0.0.1` (mit VPN) bzw. `sabnzbd`/`nzbget` (ohne VPN)
  * **API Key:** Deinen API-Key des Downloaders eintragen.
  * **Category:**
    * In Sonarr: **`tv`**
    * In Radarr: **`movies`**

> [!TIP]
> **Performance-Tipp (Direct Unpack für SABnzbd & NZBGet):**
> * **In SABnzbd:** Gehe zu **Einstellungen > Schalter** und aktiviere **Direktes Entpacken (*Direct Unpack*)**.
> * **In NZBGet:** Gehe zu **Settings > UNPACK** und setze **DirectUnpack** auf **`yes`**.
> * *Warum?* Beide Downloader entpacken RAR-Archive bereits parallel während des Herunterladens. Sobald der Download beendet ist, steht die Datei unmittelbar bereit – Sonarr und Radarr können den Instant Atomic Move ohne jegliche Wartezeit vollziehen.

> [!NOTE]
> **Warum du KEIN Remote Path Mapping brauchst:**
> In vielen veralteten Anleitungen wird das Einrichten von *Remote Path Mappings* beschrieben. Da in unserem Stack alle Container (SABnzbd, Sonarr, Radarr) denselben Mount `- ./data:/data` nutzen, stimmen die internen Pfade (`/data/usenet/complete/...`) zu 100 % überein.
> **Lass das Feld "Remote Path Mappings" leer!**
> 
> *Wann wird Remote Path Mapping überhaupt benötigt? (Troubleshooting/Fallback):*
> Nur dann, wenn dein Download-Client auf einem **externen physischen Server** oder einer externen Seedbox außerhalb deines Docker-Stacks läuft und Dateipfade zurückmeldet, die lokal an anderer Stelle eingehängt sind.

#### 3. Standardisierte TRaSH-Dateibenennung (*Media Management*)

Standardmäßig belassen Sonarr und Radarr die Dateinamen der Release-Gruppen oft unberührt. Das führt dazu, dass bei einem späteren Re-Scan oder Datenbank-Wiederherstellen essenzielle Metadaten (Audio-Codecs, HDR-Typen, Custom Formats) verloren gehen.

Aktiviere unter **Settings > Media Management**:
* **Rename Episodes / Rename Movies:** Auf `Yes` (Aktiviert) setzen.
* **Propers and Repacks:** Auf **`Do Not Prefer`** setzen *(Begründung: Repacks und Propers steuern wir gezielter über das Custom Format `Repack/Proper` – siehe [6.4](#64-deutsche-sprachprofile--custom-formats-trash-guides-scoring). Ohne dieses Custom Format werden korrigierte Releases nicht mehr bevorzugt!)*.

**Empfohlene TRaSH-Benennungsformate hinterlegen:**

* **Radarr (Filme):**
  * **Standard Movie Format:**
    ```text
    {Movie CleanTitle} {(Release Year)} [imdbid-{ImdbId}] - {[Custom Formats]}{[Quality Full]}{[MediaInfo 3D]}{[MediaInfo VideoDynamicRangeType]}{[Mediainfo AudioCodec}{ Mediainfo AudioChannels]}{[MediaInfo VideoCodec]}{-Release Group}
    ```
  * **Movie Folder Format:**
    ```text
    {Movie CleanTitle} ({Release Year}) [imdbid-{ImdbId}]
    ```

* **Sonarr (Serien):**
  * **Standard Episode Format:**
    ```text
    {Series TitleYear} - S{season:00}E{episode:00} - {Episode CleanTitle} [{Custom Formats }{Quality Full}]{[MediaInfo VideoDynamicRangeType]}[{MediaInfo VideoBitDepth}bit]{[MediaInfo VideoCodec]}[{MediaInfo AudioCodec} { MediaInfo AudioChannels}]{-Release Group}
    ```
  * **Series Folder Format:**
    ```text
    {Series TitleYear} [tvdbid-{TvdbId}]
    ```
  * **Season Folder Format:**
    ```text
    Season {season:00}
    ```

* **Ergebnis:**
  Dateien heißen danach z. B. strukturiert:
  `Dune Part Two (2024) [imdbid-tt15239678] - [German DL][Bluray-1080p][HDR][DTS-HD MA 5.1][x264]-GROUP.mkv`.
  Damit wissen Jellyfin, Sonarr und Radarr zu jedem Zeitpunkt exakt, um welche Qualität, Edition und Tonspuren es sich handelt.

> [!NOTE]
> **Warum `imdbid-` und `tvdbid-`?** Jellyfin erkennt Provider-IDs im Ordnernamen nur in der Schreibweise `[imdbid-tt…]` bzw. `[tvdbid-…]`. Die Plex-/Emby-Varianten `{imdb-…}` oder `[tvdb-…]` werden ignoriert, wodurch Jellyfin Titel wieder per Namenssuche zuordnen muss.

---

## 6.4 Deutsche Sprachprofile & Custom Formats (TRaSH Guides Scoring)

In der Vergangenheit wurden häufig statische Schlagwort-Filter genutzt (z. B. *„Must Contain: German“*). Dieser Ansatz ist heute veraltet und führt zu erheblichen Problemen:
* **Warum statische Tags schlecht sind:** Ein Release mit dem Tag `DL` (Dual Language), `Multi` oder `Ger.Dub` wird von einem simplen Wortfilter nach `German` oft übersehen oder verworfen.
* **Keine Flexibilität:** Du kannst keine Qualitätsabstufung vornehmen (z. B.: *„Nimm bevorzugt German DL. Falls nicht verfügbar, nimm reines Deutsch, und erst wenn gar nichts anderes existiert, den Originalton“*).

Die moderne Lösung sind **Custom Formats (CF)** mit punktebasierter Bewertung (*Scoring*) nach dem [TRaSH-Guides Standard](https://trash-guides.info/).

---

### Das empfohlene DACH-Scoring-Modell

Jedes gefundene Release wird von Sonarr/Radarr anhand seiner Metadaten und Release-Titel analysiert. Treffen Kriterien zu, werden Punkte addiert:

| Custom Format | Empfohlener Score | Zweck & Erklärung |
| :--- | :---: | :--- |
| **`German DL` (Dual Language)** | **`+1500`** | **Höchste Priorität:** Enthält deutsche Synchronisation UND englischen Originalton. Ermöglicht freie Sprachwahl im Player. |
| **`German` (Single Audio)** | **`+1000`** | **Solider Standard:** Reine deutsche Tonspur ohne Originalton. |
| **`German Forced` (Untertitel)** | **`+200`** | Bonus für erzwungene deutsche Untertitel bei fremdsprachigen Passagen (z. B. Klingonisch, Dothraki, Elbisch). |
| **`Repack/Proper`** | **`+5`** | Bevorzugt korrigierte Releases (`REPACK`, `PROPER`, `RERIP`) gegenüber dem fehlerhaften Original – nötig, weil *Propers and Repacks* auf `Do Not Prefer` steht. |
| **Lossless Audio (DTS-HD / TrueHD / Atmos)** | **`+100`** | Bonus für hochwertige unkomprimierte Tonspuren bei Heimkino-Nutzung. |
| **x264 / AVC (für 1080p SDR)** | **`+50`** | Bevorzugt maximale Kompatibilität ohne Transkodierungsbedarf auf älteren Abspielgeräten. |
| **CAM / Telesync / Line-Dubbed** | **`-10000`** | **Ausschluss:** Schließt minderwertige Kinomitschnitte und Vorabveröffentlichungen garantiert aus. |

---

### Custom Formats in Sonarr & Radarr einbinden (Schritt für Schritt)

#### 1. Custom Formats importieren
1. Öffne in Sonarr bzw. Radarr **Settings > Custom Formats**.
2. Klicke auf das **Plus (+)** und wähle **Import**.
3. Kopiere die offiziellen JSON-Definitionen aus den TRaSH Guides:
   * **Radarr:** [TRaSH Guides Radarr Custom Formats](https://trash-guides.info/Radarr/Radarr-collection-of-custom-formats/#german)
   * **Sonarr:** [TRaSH Guides Sonarr Custom Formats](https://trash-guides.info/Sonarr/sonarr-collection-of-custom-formats/#german)
4. Füge mindestens die Formate **`German DL`**, **`German`**, **`German Forced`** und **`Repack/Proper`** hinzu und speichere sie ab.

> [!WARNING]
> **Eigene `German DL`-Regeln:** Ein einfacher Filter wie `German.*DL` trifft auch auf rein deutsche Releases zu, weil `WEB-DL` ebenfalls „DL“ enthält (z. B. `Film.German.1080p.WEB-DL`). Nutze die TRaSH-Definitionen oder schließe `WEB-DL`/`WEB.DL` aus – `link-apps.sh` tut das automatisch.

#### 2. Punkte (Scores) im Qualitätsprofil zuweisen
1. Navigiere zu **Settings > Profiles** und klicke auf dein gewünschtes Profil (z. B. `HD-1080p` oder erstelle ein neues Profil `1080p - German`).
2. Scrolle nach unten zum Bereich **Custom Formats**.
3. Trage die Punktzahlen gemäß der Tabelle oben ein:
   * `German DL` -> `1500`
   * `German` -> `1000`
   * `German Forced` -> `200`
   * `Repack/Proper` -> `5`
4. **Sprache des Profils (nur Radarr):** Setze **Language** auf **`Any`**. Steht hier `English` oder `Original`, lehnt Radarr deutsche Releases englischsprachiger Filme als falsche Sprache ab – die Sprachauswahl übernehmen die Custom Formats. *(Sonarr v4 hat keine Profilsprache mehr.)*
5. **Upgrades & Schwellenwert einstellen:**
   * **Upgrades Allowed:** Haken setzen.
   * **Upgrade Until Custom Format Score:** Auf `1500` setzen (damit ein reines deutsches Release automatisch durch eine bessere Dual-Language-Fassung ersetzt wird, sobald eine erscheint).
   * **Minimum Custom Format Score:** Setze diesen Wert auf `1000`, wenn du **ausschließlich** deutschsprachige Medien zulassen willst. Setze ihn auf `0`, wenn englischsprachige Releases als Fallback heruntergeladen werden dürfen, falls keine deutsche Version existiert.
6. Klicke auf **Save**.

Ab sofort wählt der Stack bei jeder Suchanfrage vollautomatisch die für den deutschsprachigen Raum optimale Version aus – ganz ohne manuelle Kontrolle!

---

| Vorheriges Kapitel | Inhaltsverzeichnis | Nächstes Kapitel |
| :--- | :---: | ---: |
| [**5.0 Downloader**](../Downloader/Sabnzbd%20vs%20NZBGet.md) | [**Inhaltsverzeichnis**](../README.md#inhaltsverzeichnis) | [**7.0 Frontend (Jellyfin & Seerr)**](../Frontend/Jellyfin%20und%20Seerr.md) |