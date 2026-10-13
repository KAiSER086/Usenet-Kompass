# 3.0 Der Docker-Compose Stack

## Was sind Docker-Container und wie funktionieren sie?

Ein **Docker-Container** ist ein in sich geschlossenes Softwarepaket. Er bündelt eine Anwendung und alle ihre Abhängigkeiten – also Code, Laufzeitumgebung, Bibliotheken und Konfigurationsdateien – in einer einzigen, isolierten Einheit.

Der Container läuft in einer isolierten Umgebung, die das Host-Betriebssystem und andere Container nicht beeinträchtigt. Im Gegensatz zu traditionellen virtuellen Maschinen, die ein komplettes Betriebssystem emulieren, nutzen Docker-Container den Kernel des Host-Systems. Das macht sie extrem schlank, effizient und schnell.

### Warum ist die Arbeit mit Docker optimal?

* **Portabilität:** Container laufen überall gleich, wo Docker installiert ist. Du kannst deinen Stack problemlos auf einem Linux-Server, einem Synology-NAS oder einem Windows-System starten, ohne die Konfiguration ändern zu müssen.
* **Isolierung:** Jeder Dienst (z. B. Sonarr oder Radarr) läuft in seinem eigenen Container, wodurch Konflikte vermieden werden und die Stabilität des Gesamtsystems erhöht wird.
* **Reproduzierbarkeit:** Einmal konfiguriert, kannst du deinen gesamten Stack jederzeit exakt gleich wiederherstellen oder auf einen neuen Server umziehen.
* **Einfache Verwaltung:** Container lassen sich mit einfachen Befehlen starten, stoppen oder neu starten. Du musst dich nicht um die Installation von Abhängigkeiten auf deinem System kümmern.

### Wie funktioniert ein Docker-Compose-Stack?

Ein **Docker-Compose-Stack** ist eine Ansammlung von mehreren Docker-Containern, die in einer einzigen Datei (`docker-compose.yml`) definiert werden. Diese Datei ist die Bauanleitung für dein gesamtes System. Sie beschreibt, welche Container zusammengehören, wie sie miteinander kommunizieren sollen und welche Konfigurationen sie benötigen.

Für unseren Usenet-Guide definieren wir in dieser zentralen Datei alle Dienste wie **Gluetun (VPN)**, **SABnzbd/NZBGet (Downloader)**, **Sonarr, Radarr, Prowlarr (PVR)** und **Seerr (Requests)**. Mit einem einzigen Befehl startest du dann das gesamte System als einen zusammenhängenden "Stack".

---

## 3.1 Das System vorbereiten

Bevor wir mit der Konfiguration der `docker-compose.yml` beginnen, müssen die notwendigen Abhängigkeiten auf deinem System installiert werden: Docker und Docker Compose. Wir haben hier die Befehle für die gängigsten Linux-Distributionen zusammengefasst.

### Schnellweg: Offizielles Docker-Installationsskript (Debian, Ubuntu, Raspberry Pi OS, Fedora)

Das Skript von Docker erkennt Distribution und Version automatisch und richtet das passende Repository ein:

```bash
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER
```

Wer die Paketquellen lieber selbst einrichtet, folgt einer der Anleitungen unten.

### Installation für Debian, Raspberry Pi OS und Ubuntu

Die Befehle erkennen automatisch, ob du Debian (inkl. Raspberry Pi OS) oder Ubuntu nutzt, und verwenden das passende Docker-Repository samt Versionsnamen (z. B. `trixie`, `bookworm` oder `noble`):

```bash
# Paketlisten aktualisieren und benötigte Pakete installieren
sudo apt update
sudo apt install ca-certificates curl

# Distribution (debian/ubuntu) und Versionsnamen ermitteln
. /etc/os-release
DOCKER_DISTRO="$ID"
[ "$ID" = "raspbian" ] && DOCKER_DISTRO="debian"

# Offiziellen Docker-GPG-Schlüssel hinterlegen
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL "https://download.docker.com/linux/${DOCKER_DISTRO}/gpg" -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

# Docker-Repository für deine Distribution hinzufügen
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/${DOCKER_DISTRO} ${VERSION_CODENAME} stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Paketlisten erneut aktualisieren und Docker installieren
sudo apt update
sudo apt install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Den aktuellen Benutzer zur Docker-Gruppe hinzufügen, damit du nicht ständig sudo benutzen musst
sudo usermod -aG docker $USER
```

> [!NOTE]
> Bei Derivaten wie Linux Mint oder Pop!_OS liefert `VERSION_CODENAME` den Namen des Derivats. Nutze dort stattdessen `UBUNTU_CODENAME` (bzw. bei LMDE `DEBIAN_CODENAME`) aus `/etc/os-release` oder einfach den Schnellweg oben.

### Installation für Fedora

Ab Fedora 41 wird `dnf5` verwendet, dessen `config-manager` eine neue Syntax hat:

```bash
# Docker-Repository für Fedora hinzufügen
sudo dnf -y install dnf-plugins-core
sudo dnf config-manager addrepo --from-repofile=https://download.docker.com/linux/fedora/docker-ce.repo
# (Fedora 40 und älter: sudo dnf config-manager --add-repo https://download.docker.com/linux/fedora/docker-ce.repo)

# Docker und Docker Compose installieren
sudo dnf install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Den Docker-Dienst starten und für den Systemstart aktivieren
sudo systemctl enable --now docker

# Den aktuellen Benutzer zur Docker-Gruppe hinzufügen
sudo usermod -aG docker $USER
```

### Installation für openSUSE (Leap & Tumbleweed)

```bash
# Docker und Docker Compose installieren
sudo zypper install docker docker-compose

# Den Docker-Dienst starten und für den Systemstart aktivieren
sudo systemctl enable --now docker

# Den aktuellen Benutzer zur Docker-Gruppe hinzufügen
sudo usermod -aG docker $USER
```

### Installation für Arch Linux und Derivate

```bash
# System vollständig aktualisieren und Docker installieren (Arch unterstützt keine Teil-Updates)
sudo pacman -Syu --needed docker docker-compose

# Den Docker-Dienst starten und für den Systemstart aktivieren
sudo systemctl enable --now docker.service

# Den aktuellen Benutzer zur Docker-Gruppe hinzufügen
sudo usermod -aG docker $USER
```

### Installation für DietPi

DietPi bringt Docker als optimiertes Softwarepaket mit:

```bash
# Docker (ID 162) und Docker Compose (ID 134) installieren
sudo dietpi-software install 162 134
```

Alternativ findest du beide Pakete interaktiv über `sudo dietpi-software` unter *Search Software*.

> [!IMPORTANT]
> **Nach `usermod -aG docker` neu anmelden:** Die neue Gruppenzugehörigkeit gilt erst nach einem erneuten Login (oder per `newgrp docker` in der aktuellen Sitzung). Mitglieder der Gruppe `docker` haben faktisch Root-Rechte auf dem System – füge nur vertrauenswürdige Benutzer hinzu.

### Installation überprüfen

```bash
# Zeigt die installierte Docker-Version an
docker --version

# Zeigt die installierte Docker Compose-Version an
docker compose version
```

---

## 3.2 Konfigurationsverwaltung (.env) & Log-Rotation

Damit du vertrauliche Daten (wie VPN-Schlüssel) und systemspezifische Einstellungen (wie Benutzer-IDs und Pfade) nicht direkt in der `docker-compose.yml` verwalten musst, unterstützt der Usenet-Kompass das **Environment-File-Prinzip (`.env`)**.

### Warum eine `.env`-Datei?
* **Sicherheit:** Deine Passwörter und WireGuard-Keys verbleiben in der lokalen `.env`-Datei. Diese wird über `.gitignore` geschützt und landet niemals versehentlich in öffentlichen Repositories.
* **Zentralität:** Musst du z. B. deine Festplattenpfade (`DATA_DIR`) oder die Zeitzone ändern, passt du das an einer einzigen Stelle an.
* **Standard-Fallbacks:** Die Compose-Vorlagen im Usenet-Kompass nutzen für Benutzer-IDs, Zeitzone, Pfade und Ports das Format `${VARIABLENNAME:-standardwert}`. Fehlt ein Eintrag in der `.env`, startet der Stack mit diesen Standardwerten. Ausnahme: Die WireGuard-Zugangsdaten (`WIREGUARD_PRIVATE_KEY`, `WIREGUARD_ADDRESSES`) haben bewusst keinen Standardwert und müssen in der `.env` stehen.

### Die Vorlage `.env.example` nutzen
Kopiere einfach die bereitgestellte Vorlage in dein Projektverzeichnis:
```bash
cp .env.example .env
nano .env
```

Hier trägst du deine Benutzer-IDs (`id -u` und `id -g`), deine Zeitzone, deine WebUI-Ports und ggf. deine VPN-Zugangsdaten ein.

### Single Source of Truth: Konfiguration über `.env`
Der Usenet-Kompass folgt dem Prinzip der **Single Source of Truth**: Alle benutzer- und serverspezifischen Einstellungen – wie Benutzer-IDs (`PUID`/`PGID`), Pfade, VPN-Keys und WebUI-Ports – werden **ausschließlich in der `.env`-Datei** gepflegt. Die `docker-compose.yml` bleibt die unveränderte, saubere Blaupause. Das verhindert doppelte Werte und macht Updates zum Kinderspiel.

#### Port-Weiterleitung verstehen (`"${PORT_SABNZBD}:8080"`)
Auf vielen Heimservern laufen bereits andere Webdienste – beispielsweise Pi-hole oder ein bestehender Webserver auf Port 8080. Wenn ein Standardport belegt ist, bricht Docker mit der Fehlermeldung `bind: address already in use` ab.

In den Compose-Vorlagen sieht ein Port-Mapping daher so aus:
```text
"${PORT_SABNZBD} : 8080"
 └──────┬──────┘   └──┬─┘
  Host (Server)    Container (Intern)
```

* **Linke Seite (Host-Port, variabel in `.env`):** Bestimmt, unter welchem Port dein Server Anfragen von außen empfängt (z. B. dein Browser unter `http://server-ip:8085`).
* **Rechte Seite (Container-Port, fest):** Der unveränderliche Standardport, auf dem die Software intern im Container lauscht (z. B. intern immer `8080`).
* **Einfach veranschaulicht (Wie eine Weiche):** Du sagst Docker damit im Grunde: *„Empfange Signale von außen über Port 8085 und leite sie intern im Container an Port 8080 weiter.“* Der Dienst im Container bekommt davon gar nichts mit und arbeitet ganz normal auf seinem Standardport. So kannst du Portkonflikte kinderleicht über deine `.env` lösen, ohne die Compose-Vorlagen bearbeiten zu müssen! Container-interne Verbindungen (wie Sonarr -> SABnzbd) sprechen den Dienst weiterhin direkt über dessen Standardport an.

### Schutz vor vollen Festplatten (Docker Log-Rotation)
Docker speichert Container-Logs standardmäßig unbegrenzt. Läuft ein Downloader oder Arr-Dienst über längere Zeit, können Logs gigabyteweise Speicherplatz füllen und insbesondere auf SD-Karten (z. B. beim Raspberry Pi) oder kleinen SSDs zum Systemstillstand führen.

Alle Vorlagen im Usenet-Kompass definieren daher einen ressourcenschonenden Logging-Block:
```yaml
x-logging: &default-logging
  logging:
    driver: "json-file"
    options:
      max-size: "10m"
      max-file: "3"
```
Damit ist garantiert, dass ein Dienst niemals mehr als 30 MB (3 Dateien à 10 MB) an Logs auf deinem System belegt.

---

| Vorheriges Kapitel | Inhaltsverzeichnis | Nächstes Kapitel |
| :--- | :---: | ---: |
| [**2.0 Provider & Indexer**](../Provider%20%26%20Indexer/Provider%20%26%20Indexer.md) | [**Inhaltsverzeichnis**](../README.md#inhaltsverzeichnis) | [**4.0 VPNs & Mesh-Netzwerke**](VPNs.md) |
