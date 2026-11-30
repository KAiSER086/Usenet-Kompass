<div align="center">

# Usenet-Kompass

**Der umfassende deutsche Usenet Guide: Docker Compose Stack, Medienserver & Heimkino-Automatisierung.**

[![CI & Distro Portability Matrix](https://img.shields.io/github/actions/workflow/status/KAiSER086/Usenet-Kompass/ci.yml?branch=main&style=for-the-badge&logo=githubactions&logoColor=white&label=CI%20Matrix)](https://github.com/KAiSER086/Usenet-Kompass/actions/workflows/ci.yml)
[![Docker Compose](https://img.shields.io/badge/Docker-Compose-2496ED?style=for-the-badge&logo=docker&logoColor=white)](https://www.docker.com/)
[![Raspberry Pi 5](https://img.shields.io/badge/Raspberry%20Pi-5%20%2F%20Linux-C51A4A?style=for-the-badge&logo=raspberrypi&logoColor=white)](https://dietpi.com/)
[![Tailscale](https://img.shields.io/badge/Mesh%20VPN-Tailscale-2C5EAA?style=for-the-badge&logo=tailscale&logoColor=white)](https://tailscale.com/)
[![WireGuard](https://img.shields.io/badge/Tunnel-WireGuard-88171A?style=for-the-badge&logo=wireguard&logoColor=white)](https://www.wireguard.com/)
[![GitHub Stars](https://img.shields.io/github/stars/KAiSER086/Usenet-Kompass?style=for-the-badge&color=E3B341&logo=github)](https://github.com/KAiSER086/Usenet-Kompass/stargazers)
[![GitHub Discussions](https://img.shields.io/badge/Discussions-Hilfe%20%26%20Austausch-0969DA?style=for-the-badge&logo=github)](https://github.com/KAiSER086/Usenet-Kompass/discussions)
[![License: MIT](https://img.shields.io/badge/Lizenz-MIT-green.svg?style=for-the-badge)](LICENSE)

<br>

<p align="center">
  <b>Sicher & Privat &nbsp;•&nbsp; Ressourceneffizient &nbsp;•&nbsp; Vollautomatisiert</b><br>
  <i>Der moderne Usenet Docker Guide – vom ersten Provider bis zur fertigen Mediathek mit Jellyfin & Seerr.</i>
</p>

---

</div>

> [!NOTE]
> **Ressourcenoptimiert für Dauerbetrieb:** Dieses Setup ist für den zuverlässigen, lautlosen 24/7-Betrieb mit minimalem Stromverbrauch konzipiert – optimiert für **Raspberry Pi 5**, stromsparende Mini-PCs (z. B. Intel N100), **NAS-Systeme** (Synology, Unraid, TrueNAS) sowie gängige Linux-Distributionen (Debian, Ubuntu, DietPi, Fedora, openSUSE, Arch Linux).

## Über dieses Projekt

Der **Usenet-Kompass** ist dein umfassender **Usenet Docker Guide** für das private Medien-Setup. Alle Dienste laufen isoliert in Docker-Containern und greifen nahtlos ineinander:

* **Flexibles Netzwerk:** Wahlweise als reines lokales Heimnetz-Setup, mit SSL/TLS-Direktanbindung oder maximal abgesichert über VPN (Gluetun mit Kill-Switch).
* **Sicherer Fernzugriff (Optional):** Optionaler Zugriff von unterwegs über Tailscale Mesh-VPN – ohne offene Webinterfaces und grundsätzlich ohne Portweiterleitung am Heimrouter (eine optionale UDP-Weiterleitung beschleunigt Streams, siehe [Kapitel 4.3](Docker%20Compose%20Stack/VPNs.md#43-optional-tailscale-dienst-auf-dem-host-system-hinzufügen)).
* **Vollständige Automatisierung:** Medienanfragen über Seerr werden automatisch an Sonarr & Radarr übergeben und über NZBGet oder SABnzbd heruntergeladen.
* **Effiziente Dateiverwaltung:** Standardisierte Verzeichnisstruktur nach TRaSH-Guides – fertige Downloads werden verzögerungsfrei und ohne doppelte Schreiblast in die Mediathek verschoben.
* **Fokus auf deutsche Inhalte:** Vorkonfigurierte Profile und Custom Formats für deutsche Tonspuren und zweisprachige Veröffentlichungen (German DL).
* **Ruckelfreies Heimkino:** Praxiserprobte Codec-Empfehlungen (H.264, HEVC, AV1) und Client-Tipps zur Vermeidung von unnötiger Transkodierung und Pufferung.

---

## Workflow

```mermaid
flowchart LR
    subgraph Clients ["Nutzer & Wiedergabe"]
        User([Nutzer / Endgerät])
        Jellyfin[Jellyfin TV/App]
    end

    subgraph Stack ["Docker Compose Stack"]
        Seerr[Seerr]
        Arrs[Sonarr & Radarr]
        Prowlarr[Prowlarr]
        Downloader[SABnzbd / NZBGet]
        Gluetun{{Gluetun VPN}}
        Media[(Mediathek /data)]
    end

    subgraph Web ["Internet"]
        Indexer[(Indexer / API)]
        Provider[(Usenet Server)]
    end

    User -->|1. Titel anfragen| Seerr
    Seerr -->|2. Request weiterleiten| Arrs
    Arrs -->|3. Release suchen| Prowlarr
    Prowlarr <-->|4. Indexer abfragen| Indexer
    Arrs -->|5. NZB übergeben| Downloader
    Downloader -->|6. Download, optional via VPN| Gluetun
    Gluetun <-->|7. Verschlüsselter Transfer| Provider
    Downloader -->|8. Datei einsortieren| Media
    Media -->|9. Stream bereitstellen| Jellyfin
```

---

## Dienste im Überblick

| Dienst | Port | Kategorie | Beschreibung |
|:---|:---:|:---:|:---|
| **[Gluetun](Docker%20Compose%20Stack/VPNs.md#42-optional-das-netzwerk-sichern-mit-gluetun)** | — | Sicherheit | Optionaler VPN-Client (WireGuard/OpenVPN) mit Kill-Switch für Downloader und Indexer. |
| **[Tailscale](Docker%20Compose%20Stack/VPNs.md#43-optional-tailscale-dienst-auf-dem-host-system-hinzufügen)** | — | Netzwerk | Optionaler privater Mesh-VPN-Dienst für verschlüsselten Fernzugriff von unterwegs. |
| **[SABnzbd](Downloader/Sabnzbd%20vs%20NZBGet.md)** | `8080` | Downloader | Moderner Usenet-Downloader mit Direct Unpack, Auto-PAR2 und intelligenter Pufferung. |
| **[NZBGet](Downloader/Sabnzbd%20vs%20NZBGet.md)** | `6789` | Downloader | Schlankes C++ Leichtgewicht mit minimalem RAM-Verbrauch (< 60 MB), ideal für Systeme mit < 2 GB RAM. |
| **[Prowlarr](Arr-Stack/Prowlarr%2C%20Sonarr%2C%20Radarr.md#631-prowlarr-einrichten--dach-kategorien-konfigurieren)** | `9696` | Indexer-Hub | Zentrale Verwaltung aller Usenet-Indexer mit nativer Synchronisation. |
| **[Sonarr](Arr-Stack/Prowlarr%2C%20Sonarr%2C%20Radarr.md#632-sonarr--radarr-einrichten)** | `8989` | Serien | Automatisierte Suche, Überwachung und Verwaltung von Serien. |
| **[Radarr](Arr-Stack/Prowlarr%2C%20Sonarr%2C%20Radarr.md#632-sonarr--radarr-einrichten)** | `7878` | Filme | Automatisierte Suche, Verwaltung und Qualitäts-Upgrades für Spielfilme. |
| **[Jellyfin](Frontend/Jellyfin%20und%20Seerr.md#71-jellyfin-zum-docker-stack-hinzufügen)** | `8096` | Streaming | Quelloffener Medienserver für Smart-TVs, Mobilgeräte und Browser. |
| **[Seerr](Frontend/Jellyfin%20und%20Seerr.md#72-seerr-zum-docker-stack-hinzufügen)** | `5055` | Anfragen | Benutzerfreundliche Oberfläche zum Entdecken und Anfragen neuer Medien (Fusion aus Overseerr & Jellyseerr). |

---

## Inhaltsverzeichnis

| Kapitel | Leitfaden | Kerninhalte |
|:---:|:---|:---|
| **`1.0`** | **[Grundlagen](Grundlagen/Grundlagen.md#10-grundlagen)** | Usenet-Funktionsweise, Releasenamen entschlüsseln, Hardware-Wahl (inkl. NAS), Codecs (H.264/HEVC/AV1) |
| **`2.0`** | **[Provider & Indexer](Provider%20%26%20Indexer/Provider%20%26%20Indexer.md#20-provider-und-indexer)** | Retention, Backbones, Block-Accounts, deutsche Indexer (*Treasure-Maps*, *videothek.io*, *NewzBay*) |
| **`3.0`** | **[Docker Vorbereitung](Docker%20Compose%20Stack/Docker%20Compose%20Stack.md#30-der-docker-compose-stack)** | Container-Grundlagen, Installation unter Debian, Ubuntu, DietPi, Fedora, openSUSE, Arch |
| **`4.0`** | **[VPN & Netzwerk](Docker%20Compose%20Stack/VPNs.md#40-netzwerk--und-vpn-konfiguration)** | Direktanbindung vs. VPN (Gluetun), LAN-Bypass und optionaler Tailscale-Fernzugriff |
| **`5.0`** | **[Usenet Downloader](Downloader/Sabnzbd%20vs%20NZBGet.md#50-usenet-downloader-sabnzbd-vs-nzbget)** | Vergleich von SABnzbd und NZBGet, Direct Unpack, I/O-Tuning und Benchmarks |
| **`6.0`** | **[Automatisierung](Arr-Stack/Prowlarr%2C%20Sonarr%2C%20Radarr.md#60-prowlarr-sonarr-und-radarr)** | Prowlarr-Sync, standardisierte Speicherpfade (`/data`), German DL Custom Formats |
| **`7.0`** | **[Streaming & Requests](Frontend/Jellyfin%20und%20Seerr.md#70-jellyfin--seerr-das-frontend-deiner-mediathek)** | Jellyfin Einrichtung, Client-Empfehlungen (Moonfin, Infuse, Wholphin), Hardware-Transkodierung & Seerr |
| **`8.0`** | **[Der finale Stack](Docker%20Compose%20Stack/Finaler%20Stack.md#80-der-komplette-docker-stack)** | Vollständige `docker-compose.yml`-Vorlagen (mit/ohne VPN), Wartung, Updates & Backup |
| **`9.0`** | **[FAQ & Troubleshooting](FAQ/FAQ.md#90-faq--fehlerbehebung-troubleshooting)** | Lösungen für häufige Fehler: ExFAT/NTFS-Rechte, Gluetun & VPN, fehlgeschlagene Downloads & Importe, Pufferung & Ruckeln, Host-Header |
| **`Glossar`** | **[Usenet-Lexikon](Lexikon/Lexikon.md#usenet-lexikon)** | Fachbegriffe verständlich erklärt: Retention, PAR2, Remux, German DL, Newznab |

---

## Schnellstart

### Option A: Automatischer Installer (Empfohlen)

Führe folgenden Befehl im Terminal deines Linux-Servers oder Raspberry Pi aus:

```bash
curl -fsSL https://raw.githubusercontent.com/KAiSER086/Usenet-Kompass/main/install.sh | bash
```

**Funktionsumfang des Installers:**
* **Betriebssystem- & Paketprüfung:** Erkennt die Linux-Distribution (Debian, Ubuntu, DietPi, Arch Linux, Fedora, openSUSE, Alpine etc.) und richtet Docker sowie Docker Compose automatisch über den passenden Paketmanager ein.
* **Hardwarebeschleunigung:** Erkennt vorhandene Grafikchipsätze (Intel QuickSync / VAAPI via `/dev/dri`) und bindet sie für Jellyfin ein.
* **Downloader-Wahl:** Bietet die freie Wahl zwischen SABnzbd und NZBGet.
* **Flexible Netzwerkarchitektur:** Unterstützt sowohl Direktanbindung via SSL/TLS (Port 563) als auch VPN-Tunneling via Gluetun (inkl. automatischem Leak-Test) sowie optionalen Tailscale-Fernzugriff.
* **Automatisches App-Linking & TRaSH-Provisioning (`link-apps.sh`):** Liest API-Keys von Sonarr, Radarr und Prowlarr aus, synchronisiert die Dienste untereinander (`fullSync`), bindet Downloader an, konfiguriert das TRaSH Naming Scheme, hinterlegt DACH-Sync-Kategorien (u. a. für *Treasure-Maps* & *videothek.io*) und richtet deutsche Custom Formats (`German DL` +1500, `German` +1000) vollautomatisch ein.

---

### Option B: Bestehende Installation nachträglich verknüpfen

Falls der Docker-Compose-Stack bereits läuft und lediglich die Verknüpfung von Prowlarr, Sonarr, Radarr und Downloader automatisiert werden soll. Wechsle dazu zuerst in dein Installationsverzeichnis (dort, wo `docker-compose.yml` und `config/` liegen):

```bash
cd ~/usenet-kompass  # bzw. dein Installationsverzeichnis
curl -fsSL https://raw.githubusercontent.com/KAiSER086/Usenet-Kompass/main/link-apps.sh | bash
```

---

<details>
<summary><b>Option C: Manuelle Einrichtung mit Vorlage</b></summary>

Falls du den Stack lieber Schritt für Schritt manuell konfigurieren möchtest:

```bash
# 1. Repository klonen
git clone https://github.com/KAiSER086/Usenet-Kompass.git ~/usenet-kompass
cd ~/usenet-kompass

# 2. Verzeichnisstruktur anlegen
mkdir -p data/usenet/complete/movies data/usenet/complete/tv data/usenet/incomplete data/media/movies data/media/tv config

# 3. Vorlagen & Umgebungsvariablen anpassen und starten
cp .env.example .env
cp docker-compose.novpn.example.yml docker-compose.yml  # Ohne VPN (Standard)
# ODER mit VPN: cp docker-compose.example.yml docker-compose.yml
nano .env  # PUID/PGID, Pfade, Ports und ggf. VPN-Zugangsdaten eintragen
docker compose up -d

# 4. Apps automatisch verknüpfen
chmod +x link-apps.sh
./link-apps.sh
```
</details>

---

<div align="center" markdown="1">

### Unterstütze das Projekt

Wenn dir das Projekt hilft, freue ich mich über einen Stern auf GitHub.

</div>
---

###### Rechtlicher Hinweis

<sub>Dieses Projekt beschreibt Einrichtung und Betrieb frei verfügbarer Software (Docker, SABnzbd, NZBGet, Sonarr, Radarr, Prowlarr, Jellyfin, Seerr, Gluetun, Tailscale). Das Usenet sowie Provider, Indexer und die genannte Software sind legal. Ob ein konkreter Download zulässig ist, hängt vom Inhalt ab: Urheberrechtlich geschützte Werke dürfen nur mit Erlaubnis der Rechteinhaber oder im Rahmen gesetzlicher Ausnahmen genutzt werden; die Privatkopie (§ 53 UrhG) ist ausgeschlossen, wenn die Vorlage offensichtlich rechtswidrig hergestellt oder öffentlich zugänglich gemacht wurde. Ein geringes Entdeckungsrisiko ändert daran nichts. Für die Nutzung bist du selbst verantwortlich. Dieser Guide ist keine Rechtsberatung; Angaben ohne Gewähr.</sub>
