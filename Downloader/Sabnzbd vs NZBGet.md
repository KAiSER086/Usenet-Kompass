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
| **Raspberry Pi 5 (Heimanschluss 500 Mbit/s)** | **Volles Leitungs-Maximum:** 64,6 MB/s direkt, 61,1 MB/s über VPN (20 Verbindungen). Gigabit wurde auf dem Pi nicht gemessen. | **Volles Leitungs-Maximum:** 63,9 MB/s direkt, 59,4 MB/s über VPN (20 Verbindungen). Gigabit wurde auf dem Pi nicht gemessen. |
| **Cloud VPS (6 vCPU / AMD EPYC, Multi-Gigabit)** | **485,9 MB/s** bei 50 Verbindungen (rund 29 % schneller als NZBGet). | **376,3 MB/s** bei 50 Verbindungen. Bei 10 Verbindungen knapp vor SABnzbd. |
| **Cloud VPS (2 vCPU / AMD EPYC, 1 Gbit/s)** *(ältere Messung)* | **64 MB/s** bei 10–20 Verbindungen. | **39–47 MB/s** bei 10–20 Verbindungen (ältere NZBGet-Version). |
| **Arbeitsspeicher (RAM)** | ~350 MB bis 1,2 GB (je nach konfiguriertem RAM-Schreibcache). | **Extrem genügsam** (~40–60 MB im Leerlauf, ~150–250 MB unter Vollast). |
| **Prozessorlast** | Moderat dank SIMD-Hardwarebeschleunigung: ~20 % auf dem Pi 5 an 500 Mbit/s, ~28 % auf dem 6-vCPU-VPS bei 486 MB/s. | Vergleichbar: ~19–24 % auf dem Pi 5 an 500 Mbit/s, ~36 % auf dem 6-vCPU-VPS bei 376 MB/s. |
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
> **Das Messergebnis:** Auf einem 2-vCPU-Server sank der Durchsatz von 20 auf 30 Verbindungen um **27 %** (von 63,8 auf 46,8 MB/s), während die CPU auf 85 % hochschoss. Eine Leitung, die bereits voll ausgelastet ist, wird durch mehr Verbindungen ohnehin nicht schneller.  
> **Zu wenige Verbindungen bremsen aber auch:** Jede einzelne Verbindung liefert beim Provider nur eine begrenzte Rate – im Test mit Easynews rund **10–14 MB/s**. Mit 10 Verbindungen blieb selbst der 6-vCPU-Server deshalb bei ~100–115 MB/s stehen. Für eine volle 1-Gbit/s-Leitung (~117 MB/s) braucht es also mindestens 10–12 Verbindungen; 15–20 lassen Reserve.

| Dein Setup | Empfohlene Verbindungen | Warum? |
| :--- | :---: | :--- |
| **Heimnetz / Gigabit (bis 1.000 Mbit/s)** | **15 – 20** | Reizt die Leitung zu 100 % aus bei minimaler CPU-Last. |
| **Kleiner Server / VPS (1–2 vCPUs)** | **15** | Verhindert CPU-Überlastung und Einbrüche durch Thread-Wechsel. |
| **VPN-Betrieb (Gluetun WireGuard)** | **15 – 20** | Mehr Verbindungen bringen kaum etwas, sobald der VPN-Server limitiert (im Test ~107–115 MB/s bei 20 und ~140 MB/s bei 50 Verbindungen). |
| **Multi-Gigabit Cloud-Server (> 2,5 Gbit/s)** | **40 – 50** | Nur auf starken Servern (ab 6 vCPUs) und Multi-Gigabit-Anbindung sinnvoll – im Test bis 486 MB/s bei 50 Verbindungen. |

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

> [!NOTE]
> **Wird NZBGet noch weiterentwickelt?** Ja. Nachdem der langjährige Entwickler (hugbug) die Arbeit am ursprünglichen Projekt beendet hatte, wird NZBGet unter [nzbget.com](https://nzbget.com/) ([GitHub: nzbgetcom/nzbget](https://github.com/nzbgetcom/nzbget)) fortgeführt – das Projekt knüpft nach eigener Aussage dort an, wo das Original aufgehört hat, und erhält regelmäßig neue Versionen (in unseren Benchmarks 26.3). Das LinuxServer-Image `lscr.io/linuxserver/nzbget` nutzt diese Version. Ältere Anleitungen, die NZBGet als „eingestellt“ bezeichnen, sind überholt.

---

<details>
<summary><b>Reale Hardware-Benchmark-Ergebnisse ansehen (Raspberry Pi 5 vs. 6-vCPU-Server, mit und ohne VPN)</b></summary>

### 1. Testumgebung & Messmethodik (Messung November 2026)
* **Raspberry Pi 5:** Broadcom BCM2712 (4x Cortex-A76 @ 2,4 GHz), 8 GB RAM, NVMe-SSD, Heimanschluss mit 500 Mbit/s Download.
* **Cloud VPS (6 vCPU):** 6 vCPUs (AMD EPYC), 8 GB RAM, NVMe, Multi-Gigabit-Anbindung, Ubuntu 24.04.
* **Software:** SABnzbd 5.1.3 (`cache_limit = 1G`) und NZBGet 26.3 (Standardeinstellungen des LinuxServer-Images: `ArticleCache=0`, `WriteBuffer=0`, `DirectWrite=yes`), jeweils als frischer Container.
* **Test-Payload:** Offizielles **10-GB**-Testarchiv von SABnzbd (`test_download_10GB.nzb`) über **Easynews** per SSL/TLS (Port 563). Entpacken und Reparatur waren abgeschaltet – gemessen wird nur der Download.
* **VPN:** Gluetun mit **Mullvad** (WireGuard, Kernel-Implementierung), Server in DE/NL/CH. Auf beiden Geräten mit identischer Konfiguration.
* **Durchsatz:** Heruntergeladene Datenmenge ÷ Downloadzeit laut Historie des Downloaders (MB = 10⁶ Byte). SABnzbd lädt die PAR2-Dateien immer mit (11,2 GB), NZBGet nur bei Bedarf (10,2 GB) – der Durchsatz ist jeweils auf die tatsächlich geladene Menge gerechnet.
* **CPU:** Durchschnittliche Last des Downloader-Containers während des Downloads als Anteil am **gesamten** Gerät. Die WireGuard-Verschlüsselung läuft im Kernel und ist darin nicht enthalten.

> [!NOTE]
> **Grenzen der Messung:** Je Einstellung gab es einen Lauf. Auf dem VPS liefen parallel andere Dienste, und Mullvad wählt den Server innerhalb der Länder zufällig (beim VPS-Test: Zürich). Die Werte sind daher Richtwerte, keine exakten Grenzen – andere Provider, VPN-Anbieter und Standorte können deutlich anders ausfallen.

### 2. Raspberry Pi 5 (500 Mbit/s)

| Netzwerk | Downloader | Verbindungen | Durchsatz | CPU |
| :--- | :--- | :---: | :---: | :---: |
| Direkt | **SABnzbd** | 10 | 63,5 MB/s | ~20 % |
| Direkt | **SABnzbd** | 20 | **64,6 MB/s** | ~20 % |
| Direkt | **NZBGet** | 10 | 61,6 MB/s | ~19 % |
| Direkt | **NZBGet** | 20 | **63,9 MB/s** | ~24 % |
| VPN (Gluetun) | **SABnzbd** | 10 | 58,8 MB/s | ~15 % |
| VPN (Gluetun) | **SABnzbd** | 20 | **61,1 MB/s** | ~15 % |
| VPN (Gluetun) | **NZBGet** | 10 | 54,6 MB/s | ~14 % |
| VPN (Gluetun) | **NZBGet** | 20 | **59,4 MB/s** | ~16 % |

### 3. Cloud VPS (6 vCPU, Multi-Gigabit)

| Netzwerk | Downloader | Verbindungen | Durchsatz | CPU |
| :--- | :--- | :---: | :---: | :---: |
| Direkt | **SABnzbd** | 10 | 100,7 MB/s | ~7 % |
| Direkt | **SABnzbd** | 20 | 279,4 MB/s | ~16 % |
| Direkt | **SABnzbd** | 30 | 294,1 MB/s | ~18 % |
| Direkt | **SABnzbd** | 50 | **485,9 MB/s (Maximum)** | ~28 % |
| Direkt | **NZBGet** | 10 | 114,2 MB/s | ~8 % |
| Direkt | **NZBGet** | 20 | 254,0 MB/s | ~20 % |
| Direkt | **NZBGet** | 30 | 267,4 MB/s | ~20 % |
| Direkt | **NZBGet** | 50 | **376,3 MB/s** | ~36 % |
| VPN (Gluetun) | **SABnzbd** | 10 | 81,0 MB/s | ~7 % |
| VPN (Gluetun) | **SABnzbd** | 20 | 115,2 MB/s | ~9 % |
| VPN (Gluetun) | **SABnzbd** | 50 | **139,7 MB/s** | ~11 % |
| VPN (Gluetun) | **NZBGet** | 10 | 78,8 MB/s | ~7 % |
| VPN (Gluetun) | **NZBGet** | 20 | 106,9 MB/s | ~9 % |
| VPN (Gluetun) | **NZBGet** | 50 | **135,5 MB/s** | ~12 % |

### 4. Ältere Messung: Cloud VPS mit 2 vCPU (1 Gbit/s)

Diese Werte stammen aus einer früheren Messreihe (1-GB-Testdatei über Eweka, ältere NZBGet-Version) und zeigen, was auf einem schwachen Server passiert:

| Downloader | Verbindungen | Durchsatz | CPU |
| :--- | :---: | :---: | :---: |
| **SABnzbd** | 10 | 64,0 MB/s | ~40 % |
| **SABnzbd** | 20 | 63,8 MB/s | ~55 % |
| **SABnzbd** | 30 | 46,8 MB/s (-27 % Einbruch) | ~85 % (CPU-Limit) |
| **NZBGet** | 10 | 39,4 MB/s | ~18 % |
| **NZBGet** | 20 | 47,1 MB/s | ~25 % |

### 5. Erkenntnisse
1. **Am Raspberry Pi 5 limitiert die Leitung, nicht die Software:** Beide Downloader schöpfen die 500-Mbit/s-Leitung voll aus (~64 MB/s) und nutzen dabei nur rund ein Fünftel der CPU. Ob der Pi eine Gigabit-Leitung (~117 MB/s) ausreizt, wurde nicht gemessen – die CPU-Reserven sprechen dafür.
2. **SABnzbd vs. NZBGet auf starker Hardware:** Mit vielen Verbindungen ist SABnzbd vorne (50 Verbindungen: 486 vs. 376 MB/s, rund **29 %** mehr) – dank `sabctools` mit AVX2-SIMD und RAM-Cache. Bei 10 Verbindungen lag NZBGet knapp vorne, bei 20 SABnzbd um rund 10 %. Anders als in älteren Versionen bricht NZBGet 26 mit mehr Verbindungen nicht mehr ein, sondern skaliert mit.
3. **VPN-Verlust hängt von der Leitung ab:**
   * **Am Pi (500 Mbit/s):** nur rund **5–11 %** weniger – der VPN-Server ist schneller als die Heimleitung.
   * **Auf dem VPS:** Bei 20 Verbindungen rund **58–59 %** weniger (SABnzbd 279 → 115 MB/s), bei 50 Verbindungen rund **64–71 %** weniger (SABnzbd 486 → 140 MB/s). Ab etwa 1 Gbit/s wird der VPN-Server zum Flaschenhals.
4. **Die CPU ist auf 6 vCPUs kein Engpass** (maximal ~36 %). Auf 2 vCPUs dagegen schon – dort lohnen mehr als 20 Verbindungen nicht.
5. **Fazit:** Bis etwa Gigabit sind beide Downloader gleichwertig schnell, und ein VPN kostet kaum Leistung. Wer darüber hinaus maximale Downloadraten will, setzt auf **SABnzbd** mit nativer SSL-Verschlüsselung (Port 563) ohne VPN-Tunnel.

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

Die folgenden Blöcke gehören unter `services:` in deine `docker-compose.yml`. Sie zeigen die **Standard-Variante ohne VPN**. Nutzt du Gluetun aus [Kapitel 4.2](../Docker%20Compose%20Stack/VPNs.md#42-optional-das-netzwerk-sichern-mit-gluetun), passe sie wie im Kasten [„Mit VPN (Gluetun)“](#mit-vpn-gluetun-ports-durch-network_mode-ersetzen) beschrieben an.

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
    ports:
      - "${PORT_SABNZBD:-8080}:8080" # SABnzbd WebUI
    restart: unless-stopped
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
    ports:
      - "${PORT_NZBGET:-6789}:6789" # NZBGet WebUI
    restart: unless-stopped
```

#### Mit VPN (Gluetun): `ports` durch `network_mode` ersetzen

Läuft der Downloader hinter Gluetun, hat er keinen eigenen Netzwerk-Stack mehr. **Entferne** dann den `ports:`-Abschnitt (die Ports veröffentlicht Gluetun, siehe [Kapitel 4.2](../Docker%20Compose%20Stack/VPNs.md#gluetun-mit-wireguard-einrichten)) und ergänze stattdessen:

```yaml
    depends_on:
      gluetun:
        condition: service_healthy # erst starten, wenn der VPN-Tunnel steht
    network_mode: "service:gluetun" # gesamter Datenverkehr läuft durch den VPN-Tunnel
```

> [!WARNING]
> `network_mode: "service:gluetun"` und `depends_on: gluetun` funktionieren **nur**, wenn der Dienst `gluetun` in derselben `docker-compose.yml` existiert. Ohne VPN führen diese Zeilen zu einem Fehler beim Start. Und `ports:` darf zusammen mit `network_mode: "service:…"` nicht verwendet werden.

#### Dienst starten und Webinterface aufrufen

Starte den Stack mit:

```bash
docker compose up -d
```

Anschließend erreichst du das Webinterface:

* **SABnzbd:** `http://deine-server-ip:8080` oder `http://<tailscale-ip>:8080`
  * *Tipp:* Erhältst du beim Aufruf über einen Hostnamen (z. B. Tailscale MagicDNS) eine Host-Header-Sicherheitsmeldung, trage den Hostnamen unter **Einstellungen > Spezial > `host_whitelist`** ein (siehe [FAQ](../FAQ/FAQ.md#problem-sabnzbd-meldet-access-denied--host-header-fehler-tailscale--fernzugriff)).
  * *Zugriff über Tailscale:* SABnzbd behandelt nur private Netze (RFC 1918) als lokal – Tailscale-Adressen (`100.64.0.0/10`) gelten als **extern** und sind standardmäßig gesperrt. Trage dafür deine Netze unter **Einstellungen > Spezial > `local_ranges`** ein (z. B. `192.168.178.0/24, 100.64.0.0/10`), statt den **externen Internetzugang** (*Einstellungen > Allgemein*) auf „Volle Weboberfläche“ zu stellen. Diese Stufe öffnet die komplette Oberfläche samt Provider-Zugangsdaten für alle Nicht-lokalen Adressen und ist nur geschützt, wenn ein Benutzername und Passwort gesetzt sind – lege diese in jedem Fall fest.
* **NZBGet:** `http://deine-server-ip:6789` oder `http://<tailscale-ip>:6789`
  * *Sicherheit:* Das LinuxServer-Image startet mit den Standard-Zugangsdaten `nzbget` / `tegbzn6789`. Ändere sie direkt nach dem ersten Login unter **Settings > Security** (`ControlUsername`/`ControlPassword`). `link-apps.sh` liest die neuen Zugangsdaten automatisch aus der `nzbget.conf`.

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
   * **Temporärer Download-Ordner:** `/data/usenet/incomplete` *(bzw. `/incomplete`, wenn du ihn wie oben beschrieben auf eine separate SSD ausgelagert hast)*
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
   * Unter **Settings > Paths** überprüfe bzw. setze **DestDir** auf `/data/usenet/complete` und **InterDir** auf `/data/usenet/incomplete` (bzw. `/incomplete` bei ausgelagerter SSD).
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