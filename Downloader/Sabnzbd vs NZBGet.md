# 5.0 Usenet Downloader: SABnzbd vs. NZBGet

Nachdem dein Netzwerk (wahlweise mit Gluetun und Tailscale oder als reines lokales Setup) steht, geht es an das Herzstück deines Setups: den Usenet-Downloader. Wir stellen dir hier die beiden führenden Optionen vor – **SABnzbd** (unsere Standard-Empfehlung) und **NZBGet** (die leichtgewichtige Alternative für speicherarme Systeme).

---

## SABnzbd vs. NZBGet: Performance-Vergleich & Systemarchitektur

Früher galt in der Usenet-Community oft die Faustregel, dass Python-basierte Downloader wie SABnzbd zu ressourcenintensiv für sparsame Hardware wie den Raspberry Pi seien und für maximale Durchsätze zwingend das in C++ geschriebene NZBGet genutzt werden müsse.

**Aktuelle Hardware-Messungen zeigen ein differenziertes Bild:**

Moderne Versionen von SABnzbd nutzen Python mit **`sabctools`** – nativen, hochoptimierten C-Erweiterungen mit Hardware-SIMD-Unterstützung (**ARM NEON** auf dem Raspberry Pi 5 und **AVX2** auf x86-Systemen). Damit wird die CPU-intensive yEnc-Dekodierung und CRC32-Prüfsummenberechnung direkt auf Hardware-Ebene ausgeführt.

| Kriterium | SABnzbd *(Standard-Empfehlung)* | NZBGet *(Leichtgewicht)* |
| :--- | :--- | :--- |
| **Architektur** | Python mit nativen C-Erweiterungen (**`sabctools`** mit ARM NEON & AVX2 SIMD). | Natives, Multi-Threaded C++. |
| **Max. Durchsatz (Raspberry Pi 5)** | **Volles Leitungs-Maximum** (59,3 MB/s netto an 500 Mbit/s, ~35–45 % CPU). An Gigabit nicht gemessen. | **Volles Leitungs-Maximum** (59,3 MB/s netto an 500 Mbit/s, ~15–20 % CPU). An Gigabit nicht gemessen. |
| **Cloud VPS (2 vCPU / AMD EPYC)** | **Hervorragend (64 MB/s)** bei 10–20 Verbindungen. | **39–47 MB/s** bei 10–20 Verbindungen. |
| **Arbeitsspeicher (RAM)** | ~350 MB bis 1,2 GB (je nach konfiguriertem RAM-Schreibcache). | **Extrem genügsam** (~40–60 MB im Leerlauf, ~150–250 MB unter Vollast). |
| **Prozessorlast** | Sehr moderat dank SIMD-Hardwarebeschleunigung. | Minimal (< 15 % CPU-Auslastung bei Gigabit). |
| **Direct Unpack** | **Nativ integriert**: Entpackt RAR-Archive parallel während des Downloads (*Einstellungen > Schalter*). | **Nativ integriert**: Entpackt RAR-Archive parallel während des Downloads (*Settings > UNPACK > DirectUnpack*). |
| **Weboberfläche & UX** | Modern, intuitiv, responsive und mit erstklassiger Warteschlangenverwaltung. | Funktional und schlank, optisch jedoch etwas in die Jahre gekommen. |

---

### Der wahre Flaschenhals: I/O-Architektur & Festplatten-Thrashing

Wenn ein Usenet-Download auf einem Server oder Raspberry Pi unerwartet bei 20–30 MB/s einbricht, liegt die Ursache sehr häufig **nicht an der Prozessorleistung**, sondern an der Festplatten-Architektur:

Usenet-Downloads bestehen aus tausenden winzigen Segmenten (Artikeln), die parallel aus dem Netzwerk eintreffen. Werden diese Fragmente direkt und unzusammenhängend auf eine langsame mechanische Festplatte (HDD) geschrieben, tritt massives **Head-Thrashing** auf – die Lese-/Schreibköpfe der Festplatte springen ununterbrochen hin und her, wodurch der I/O-Durchsatz der HDD auf unter 30 MB/s zusammenbricht.

> [!TIP]
> #### Die goldene I/O-Regel für maximale Download-Geschwindigkeit:
> 1. **Schneller Zwischenspeicher (empfohlen bei HDD-Mediathek):** Liegt deine Mediathek auf einer HDD, lohnt es sich, nur den temporären Download-Ordner auf eine **SSD oder NVMe** auszulagern. Weil `incomplete` dann auf einem anderen Laufwerk liegt als `/data`, braucht er ein eigenes Volume (siehe [5.1 – SSD als Zwischenspeicher](#optional-temporärer-download-ordner-auf-ssd)). SABnzbd/NZBGet verschieben den fertigen Download einmalig nach `/data/usenet/complete` – der anschließende Import durch Sonarr/Radarr bleibt ein Instant Atomic Move.
> 2. **RAM-Schreibcache in SABnzbd aktivieren:** Stelle in SABnzbd unter **Einstellungen > Allgemein > Cache-Begrenzung** (`cache_limit`) einen Puffer von **`1G`** (oder mindestens `512M`) ein. Dadurch puffert SABnzbd ankommende Segmente im Arbeitsspeicher und schreibt sie in großen, sequenziellen Blöcken auf die SSD – die I/O-Last sinkt drastisch.
> 3. **Instant Atomic Move:** Nach Abschluss verschieben Sonarr und Radarr die Datei in Millisekunden per Hardlink/Atomic Move in dein Medienverzeichnis (`/data/media`), ohne Daten auf der Festplatte zeitaufwendig kopieren zu müssen.

---

### Wie viele Verbindungen sollte ich eintragen? (Warum weniger oft mehr ist)

Ein häufiger Konfigurationsfehler lautet: *„Mein Provider erlaubt 50 Verbindungen, also trage ich auch 50 ein.“* In der Praxis führt das auf vielen Systemen jedoch zum Gegenteil: **Der Download wird langsamer und die CPU überlastet.**

> [!NOTE]
> **Das „Stau-auf-der-Autobahn“-Prinzip (CPU-Last pro Verbindung):**  
> Jede Verbindung ist ein eigener verschlüsselter TLS-Tunnel, dessen Daten die CPU entschlüsseln, prüfen und dekodieren muss. Auf einem Server mit wenigen Kernen (1–2 vCPUs) wird die CPU dadurch ab einer gewissen Verbindungszahl zum Engpass – zusätzliche Verbindungen bringen dann keinen Durchsatz mehr, sondern nur noch Last.  
> **Das Messergebnis:** Auf einem 2-vCPU-Server sank der Durchsatz von 20 auf 30 Verbindungen um **27 %** (von 63,8 auf 46,8 MB/s), während die CPU auf 85 % hochschoss. Eine Leitung, die bereits voll ausgelastet ist, wird durch mehr Verbindungen ohnehin nicht schneller – an einer 1-Gbit/s-Leitung reichen erfahrungsgemäß 15–20 Verbindungen.

| Dein Setup | Empfohlene Verbindungen | Warum? |
| :--- | :---: | :--- |
| **Heimnetz / Gigabit (bis 1.000 Mbit/s)** | **15 – 20** | Reizt die Leitung zu 100 % aus bei minimaler CPU-Last. |
| **Kleiner Server / VPS (1–2 vCPUs)** | **15** | Verhindert CPU-Überlastung und Einbrüche durch Thread-Wechsel. |
| **VPN-Betrieb (Gluetun WireGuard)** | **15 – 20** | Mehr Verbindungen überwinden das Limit deines VPN-Servers nicht (im Test ~93 MB/s). |
| **Multi-Gigabit Cloud-Server (> 2,5 Gbit/s)** | **40 – 50** | Nur auf starken Servern (ab 6 vCPUs) und Multi-Gigabit-Anbindung nötig, um 300+ MB/s zu ziehen. |

> [!TIP]
> **Praxis-Tipp:** Starte immer mit **15 Verbindungen**. Wenn du deine vertragliche Leitungsgeschwindigkeit erreichst, belasse es dabei! Erhöhe nur in 2er-Schritten, falls deine Leitung noch nicht voll ausgelastet wird.

---

### Entscheidungshilfe: Welcher Downloader für dich?

* **Wähle SABnzbd (Empfohlen):**
  * Du nutzt einen **Raspberry Pi 5 (4 GB oder 8 GB)**, einen **Intel N100 / x86-Homeserver** oder einen Cloud-VPS mit mindestens 2 GB RAM.
  * Du bevorzugst ein modernes, komfortables Webinterface mit exzellenter Fehlerdiagnose, detaillierter Historie und flexibler Warteschlangenverwaltung.
  * Du möchtest einen großen RAM-Schreibcache (z. B. 1 GB) nutzen, um I/O-Zugriffe auf die SSD maximal zu bündeln.
* **Wähle NZBGet:**
  * Du betreibst ein extrem sparsames System mit **unter 2 GB RAM** (z. B. Raspberry Pi 3, 1-GB-VPS oder ein altes NAS).
  * Du suchst minimale RAM-Auslastung (< 60 MB im Leerlauf, < 250 MB unter Volllast) bei voller nativer C++-Effizienz – ohne auf Features wie Direct Unpack verzichten zu müssen.

---

<details>
<summary><b>Reale Hardware-Benchmark-Ergebnisse ansehen (RPi 5 vs. 2-vCPU vs. 6-vCPU Server)</b></summary>

### 1. Testumgebung & Messmethodik
* **Raspberry Pi 5:** Broadcom BCM2712 (4x Cortex-A76 @ 2.4 GHz), 8 GB RAM, NVMe SSD, 500 Mbit/s via WireGuard-VPN.
* **Cloud VPS (2 vCPU):** 2 vCPUs (AMD EPYC), 4 GB RAM, Enterprise NVMe, 1 Gbit/s Uplink via WireGuard-VPN.
* **Cloud VPS (6 vCPU):** 6 vCPUs (AMD EPYC), 8 GB RAM, Enterprise NVMe, Multi-Gigabit Uplink – getestet mit und ohne WireGuard-VPN (Gluetun).
* **Test-Payload:** Offizielles 1.000 MB SABnzbd-Testarchiv über Eweka SSL/TLS (Port 563).
* **VPN:** WireGuard über Gluetun zu einem kommerziellen VPN-Server – andere Anbieter und Server können deutlich schneller oder langsamer sein.

> [!NOTE]
> **Grenzen der Messung:** Bei über 200 MB/s ist eine 1-GB-Datei in wenigen Sekunden geladen. Verbindungsaufbau und Messungenauigkeit fallen dann stark ins Gewicht – die Werte der schnellen Server sind daher eher Richtwerte als exakte Grenzen. Die Spalte *Downloadzeit* ist aus der Dateigröße und dem gemessenen Durchsatz berechnet (1.000 MB ÷ MB/s).

### 2. Durchsatz & Downloadzeit (1 GB Testdatei)

| Server & Setup | Downloader | Verbindungen | Durchsatz | Downloadzeit | CPU-Auslastung |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **RPi 5 (NVMe + 1G Cache)** | **SABnzbd** | **20** | **59,34 MB/s (100 % Leitung)** | **≈ 16,9 s** | ~35–45 % |
| **RPi 5 (NVMe)** | **NZBGet** | **20** | **59,34 MB/s (100 % Leitung)** | **≈ 16,9 s** | ~15–20 % |
| **Cloud VPS (2 vCPU AMD)** | **SABnzbd** | **10** | **64,00 MB/s** | **≈ 15,6 s** | ~40 % |
| **Cloud VPS (2 vCPU AMD)** | **NZBGet** | **10** | **39,40 MB/s** | **≈ 25,4 s** | ~18 % |
| **Cloud VPS (2 vCPU AMD)** | **SABnzbd** | **20** | **63,80 MB/s** | **≈ 15,7 s** | ~55 % |
| **Cloud VPS (2 vCPU AMD)** | **NZBGet** | **20** | **47,10 MB/s** | **≈ 21,2 s** | ~25 % |
| **Cloud VPS (2 vCPU AMD)** | **SABnzbd** | **30** | **46,80 MB/s (-27 % Einbruch)** | **≈ 21,4 s** | ~85 % (CPU-Limit) |
| **Cloud VPS (6 vCPU) + VPN** | **SABnzbd** | **20** | **93,00 MB/s (VPN-Limit)** | **≈ 10,8 s** | ~52 % |
| **Cloud VPS (6 vCPU) Direkt** | **NZBGet** | **20** | **155,14 MB/s** | **≈ 6,4 s** | ~32 % |
| **Cloud VPS (6 vCPU) Direkt** | **SABnzbd** | **20** | **233,10 MB/s** | **≈ 4,3 s** | ~29 % |
| **Cloud VPS (6 vCPU) Direkt** | **NZBGet** | **50** | **135,75 MB/s** | **≈ 7,4 s** | ~30 % |
| **Cloud VPS (6 vCPU) Direkt** | **SABnzbd** | **50** | **363,30 MB/s (Maximum)** | **≈ 2,8 s** | ~28 % |

### 3. Erkenntnisse
1. **SABnzbd vs. NZBGet auf Multi-Core (6 vCPUs):**
   * **Warum waren beide auf dem Raspberry Pi 5 gleich schnell?** Auf dem Pi limitierte die **500-Mbit/s-Internetleitung** (physikalische Netto-Grenze bei ~59,3 MB/s) beide Downloader gleichermaßen. Keines der Programme kam dort an sein Rechen- oder Durchsatzlimit.
   * **Skaliert der Raspberry Pi 5 an Gigabit?** Das wurde nicht gemessen. Da beide Downloader bei 59 MB/s noch deutliche CPU-Reserven hatten (SABnzbd ~35–45 %, NZBGet ~15–20 %), sind die ~112–115 MB/s einer Gigabit-Leitung mit NVMe-SSD wahrscheinlich erreichbar – belegt ist es nicht.
   * **Warum ist SABnzbd auf dem 6-vCPU-Server so viel schneller?** Bei offener Multi-Gigabit-Anbindung im Rechenzentrum entscheidet die Software: SABnzbd (yEnc-Dekodierung und CRC32-Prüfung per `sabctools` mit AVX2-SIMD, dazu der RAM-Schreibcache) steigerte sich von 20 auf 50 Verbindungen von **233,1 auf 363,3 MB/s**. NZBGet wurde mit mehr Verbindungen dagegen sogar langsamer (**155,1 → 135,8 MB/s**) – bei 50 Verbindungen war SABnzbd damit rund **2,7-mal so schnell**. Die genaue Ursache des NZBGet-Einbruchs haben wir nicht untersucht.
2. **VPN-Leistungsverlust ermittelt (-60 % bis -74 %):**
   * Bei identischen **20 Verbindungen** sank die Downloadrate durch den WireGuard-Tunnel von **233,1 MB/s auf 93,0 MB/s – rund 60 % weniger** – bei fast doppelter CPU-Last (~52 % statt ~29 %).
   * Im Vergleich zum Maximum ohne VPN (50 Verbindungen mit 363,3 MB/s) lag der VPN-Durchsatz sogar rund **74 %** darunter.
   * Dieses Limit gilt für den getesteten VPN-Server – mit einem anderen Anbieter oder Standort kann es deutlich anders ausfallen.
3. **Kein CPU-Engpass auf 6 vCPUs:** Auf dem 2-vCPU-Server sank der Durchsatz von 20 auf 30 Verbindungen um 27 %. Mit 6 vCPUs trat dieser Engpass nicht auf: Selbst bei 50 Verbindungen und über 360 MB/s lag die CPU-Last bei ~28 %.
4. **Fazit:** Wer maximale Downloadraten über Gigabit erzielen will, setzt auf **SABnzbd** mit nativer SSL-Verschlüsselung des Usenet-Providers (Port 563) ohne zwischengeschalteten VPN-Tunnel.

</details>

---

## 5.1 Downloader zur docker-compose.yml hinzufügen

Wir zeigen dir hier die Konfiguration für beide Downloader. In unserem Standard-Setup kommt **SABnzbd** zum Einsatz.

### Konfigurations- und Datenordner erstellen

Führe diese Befehle im Projektverzeichnis (`~/usenet-kompass`) aus:

```bash
mkdir -p config/sabnzbd config/nzbget
mkdir -p data/usenet/complete/movies data/usenet/complete/tv
mkdir -p data/usenet/incomplete
mkdir -p data/media/movies data/media/tv
```

#### Wichtiger Hinweis zu Speicherpfaden (TRaSH-Guides Standard)

Wir binden den gesamten Datenordner als ein einziges Volume (`${DATA_DIR:-./data}:/data`) ein. Dadurch können Sonarr und Radarr später fertige Downloads über **Instant Atomic Moves** in Millisekunden in deine Mediathek verschieben, ohne die Festplatte durch zeitaufwendiges Kopieren zu belasten.

Wenn du deine Daten auf einer externen Festplatte ablegen möchtest (z. B. gemountet unter `/mnt/daten/medien`), setze in der `.env` einfach `DATA_DIR=/mnt/daten/medien` – alle Dienste nutzen den Pfad dann automatisch. Direkt in der Compose-Datei entspricht das:

```yaml
volumes:
  - ${CONFIG_DIR:-./config}/sabnzbd:/config 
  - /mnt/daten/medien:/data
```

Stelle sicher, dass der angegebene Ordner auf deinem Host-System existiert und der Benutzer, unter dem die Container laufen (`PUID`), die notwendigen Schreibrechte besitzt.

#### Optional: Temporärer Download-Ordner auf SSD

Liegt `/data` auf einer HDD, kannst du nur den temporären Ordner auf eine SSD legen. Er wird **ausschließlich beim Downloader** zusätzlich eingebunden – Sonarr und Radarr brauchen ihn nicht:

```yaml
volumes:
  - ${CONFIG_DIR:-./config}/sabnzbd:/config
  - /mnt/hdd/medien:/data          # Mediathek & fertige Downloads (HDD)
  - /mnt/ssd/incomplete:/incomplete # Temporäre Download-Fragmente (SSD)
```

Trage dann im Downloader als temporären Ordner `/incomplete` statt `/data/usenet/incomplete` ein (SABnzbd: *Temporärer Download-Ordner*, NZBGet: *InterDir*). Der Ordner für fertige Downloads bleibt `/data/usenet/complete`, damit Sonarr und Radarr weiterhin per Atomic Move importieren können.

---

### Option A: SABnzbd hinzufügen (Standard-Empfehlung)

```yaml
  sabnzbd:
    image: lscr.io/linuxserver/sabnzbd:latest
    container_name: sabnzbd
    environment:
      - PUID=${PUID:-1000} # aus der .env (id -u)
      - PGID=${PGID:-1000} # aus der .env (id -g)
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/sabnzbd:/config
      - ${DATA_DIR:-./data}:/data
    restart: unless-stopped
    depends_on:
      gluetun:
        condition: service_healthy # erst starten, wenn der VPN-Tunnel steht
    network_mode: "service:gluetun"
```

---

### Option B: NZBGet hinzufügen (Leichtgewicht)

```yaml
  nzbget:
    image: lscr.io/linuxserver/nzbget:latest
    container_name: nzbget
    environment:
      - PUID=${PUID:-1000} # aus der .env (id -u)
      - PGID=${PGID:-1000} # aus der .env (id -g)
      - TZ=${TZ:-Europe/Berlin}
    volumes:
      - ${CONFIG_DIR:-./config}/nzbget:/config
      - ${DATA_DIR:-./data}:/data
    restart: unless-stopped
    depends_on:
      gluetun:
        condition: service_healthy # erst starten, wenn der VPN-Tunnel steht
    network_mode: "service:gluetun"
```

> **Wichtiger Hinweis:** Die Zeile `network_mode: "service:gluetun"` leitet den gesamten Datenverkehr des Downloaders über den sicheren VPN-Tunnel.

#### Dienst starten und Webinterface aufrufen

Starte den Stack mit:

```bash
docker compose up -d
```

Anschließend erreichst du das Webinterface:

* **SABnzbd:** `http://deine-server-ip:8080` oder `http://<tailscale-ip>:8080`
  * *Tipp:* Erhältst du beim Aufruf über einen Hostnamen (z. B. Tailscale MagicDNS) eine Host-Header-Sicherheitsmeldung, trage den Hostnamen unter **Einstellungen > Spezial > `host_whitelist`** ein (siehe [FAQ](../FAQ/FAQ.md#problem-sabnzbd-meldet-access-denied--host-header-fehler-tailscale--fernzugriff)). Setze **nicht** `inet_exposure = 5` – damit wäre SABnzbd ohne Anmeldung vollständig von außen bedienbar.
* **NZBGet:** `http://deine-server-ip:6789` oder `http://<tailscale-ip>:6789`

---

## 5.2 Downloader konfigurieren: Usenet-Provider & Server-Prioritäten

### Wichtig: Haupt-Provider vs. Backup-Blockaccount richtig einrichten

Wenn du neben deiner Flatrate (z. B. Eweka) einen Block-Account (z. B. NewsgroupDirect) als Backup nutzt, musst du **Prioritäten** vergeben, damit dein bezahltes Datenvolumen nicht unnötig verbraucht wird:

* **Haupt-Provider (Flatrate):** Priorität auf **`0`** setzen.
* **Block-Account (Backup):** Priorität auf **`1`** (oder höher) setzen. Entscheidend ist allein die Priorität (SABnzbd) bzw. das Level (NZBGet) – die Option „Optional“ macht einen Server **nicht** zum Backup, sondern erlaubt nur, dass er ausfallen darf.
* *Effekt:* Der Downloader lädt 100 % der Daten vom Hauptprovider. Nur wenn dort ein Segment durch DMCA gelöscht wurde, holt er genau diesen fehlenden Teil vom Backup-Blockaccount.

---

### SABnzbd: Usenet-Provider & Performance einrichten

1. **Einstellungen öffnen:** Klicke oben rechts auf das **Zahnrad-Symbol**.
2. **Server hinzufügen:** Wähle links **"Server"** und klicke auf **"Server hinzufügen"**.
   * **Hostname:** Die News-Server-Adresse deines Providers (z. B. `news.eweka.nl`).
   * **Port:** **`563`** (oder `443`) für verschlüsseltes SSL/TLS.
   * **SSL:** Haken bei **"SSL verwenden"** aktivieren.
   * **Benutzername & Passwort:** Deine Zugangsdaten vom Provider.
   * **Verbindungen:** Starte mit **`15–20`** Verbindungen (Sweet-Spot für maximale Bandbreite bei minimaler Systemlast).
   * **Priorität:** `0` für Hauptserver, `1` für Backup-Blockaccounts.
3. **Pfade anpassen:** Unter **Einstellungen > Ordner**:
   * **Ordner für fertige Downloads:** `/data/usenet/complete`
   * **Temporärer Download-Ordner:** `/data/usenet/incomplete` *(auf schneller SSD/NVMe)*
4. **Kategorien für *arr anlegen:** Unter **Einstellungen > Kategorien**:
   * **`movies`**: Ordner/Pfad `movies` (ergibt `/data/usenet/complete/movies`)
   * **`tv`**: Ordner/Pfad `tv` (ergibt `/data/usenet/complete/tv`)
5. **Direct Unpack aktivieren (Empfohlen):**
   * Unter **Einstellungen > Schalter** die Option **Direktes Entpacken** (*Direct Unpack*) aktivieren.
   * *Effekt:* Archive werden bereits während des Herunterladens parallel entpackt. Die Wartezeit nach Download-Ende schrumpft auf wenige Sekunden.
6. **RAM-Schreibcache konfigurieren:**
   * Unter **Einstellungen > Allgemein > Tuning** die **Cache-Begrenzung** (`cache_limit`) auf **`1G`** (bei mindestens 4 GB System-RAM) oder `512M` setzen.
   * *Effekt:* Schützt Festplatten vor I/O-Spitzen und garantiert stabile Höchstgeschwindigkeiten.
7. **Testen & Speichern:** Klicke auf **"Server testen"** und speichere die Konfiguration.

![Sabnzbd-Provider](sabnzbd-provider.gif)

---

### NZBGet: Usenet-Provider & Performance einrichten

1. **Einstellungen öffnen:** Klicke im Menü auf **"Settings"**.
2. **News-Server:** Wähle in der linken Leiste **"NEWS-SERVERS"**.
3. **Server-Daten eintragen:**
   * **Name:** Z. B. `Eweka`.
   * **Host:** Die Server-Adresse des Anbieters.
   * **Port:** **`563`**.
   * **Encryption:** Auf **`yes`** (SSL aktivieren) setzen.
   * **User & Password:** Deine Anmeldedaten.
   * **Connections:** Starte mit **`15–20`** Verbindungen.
   * **Level:** Setze `0` für den Hauptserver und `1` für Blockaccounts.
4. **Pfade & Kategorien anpassen:**
   * Unter **Settings > Paths** überprüfe bzw. setze **DestDir** auf `/data/usenet/complete` und **InterDir** auf `/data/usenet/incomplete`.
   * Unter **Settings > Categories** die Kategorien `movies` und `tv` mit den jeweiligen Unterverzeichnissen anlegen.
5. **Direct Unpack aktivieren (Empfohlen):**
   * Gehe in den Einstellungen auf **"UNPACK"**.
   * Setze die Option **DirectUnpack** auf **`yes`**.
   * *Effekt:* NZBGet entpackt RAR-Archive parallel während des Herunterladens. Sobald der Download beendet ist, steht die fertige Mediendatei unmittelbar für Sonarr/Radarr bereit.
6. **Speichern:** Klicke auf **"Save all changes"** (und ggf. **"Reload NZBGet"**) und teste mit **"Test Connection"**.

![NZBGet-Provider](nzbget-provider.gif)

---

| Vorheriges Kapitel | Inhaltsverzeichnis | Nächstes Kapitel |
| :--- | :---: | ---: |
| [**4.0 VPNs & Netzwerk**](../Docker%20Compose%20Stack/VPNs.md) | [**Inhaltsverzeichnis**](../README.md#inhaltsverzeichnis) | [**6.0 Arr-Stack**](../Arr-Stack/Prowlarr%2C%20Sonarr%2C%20Radarr.md) |