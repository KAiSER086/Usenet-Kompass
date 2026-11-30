# 4.0 Netzwerk- und VPN-Konfiguration

Nachdem wir die zentralen Konzepte verstanden und Docker Compose eingerichtet haben, widmen wir uns der Netzwerkarchitektur deines Stacks. Hierbei hast du die freie Wahl zwischen zwei bewährten Ansätzen: **Direktanbindung ohne VPN** oder **zusätzliches VPN-Tunneling mit Gluetun**. Bei Bedarf richten wir anschließend optional den sicheren Fernzugriff via **Tailscale** ein.

---

## 4.1 Die Wahl der Netzwerkarchitektur: Direktanbindung vs. VPN

Usenet-Verbindungen werden standardmäßig über **SSL/TLS (Port 563)** aufgebaut und sind somit auf Transportebene vollständig verschlüsselt. Ob du zusätzlich ein VPN zwischenschaltest, liegt in deinem eigenen Ermessen:

| Kriterium | Direktanbindung (Ohne VPN) | Mit VPN (Gluetun-Tunneling) |
| :--- | :--- | :--- |
| **Verschlüsselung** | **SSL/TLS (Port 563)** direkt zum Usenet-Server. | Doppelte Verschlüsselung: **WireGuard/OpenVPN** + SSL/TLS. |
| **Download-Performance** | **100 % native Leitungsgeschwindigkeit**, keine MTU-Reduktion (1500), kein VPN-Overhead. Skaliert auf schnellen Servern bis **~486 MB/s (~3,9 Gbit/s)**. | Am Raspberry Pi mit 500 Mbit/s nur **rund 5–11 % weniger**. Auf einem Multi-Gigabit-Server (6 vCPU, Mullvad WireGuard) dagegen max. **~140 MB/s** statt bis zu 486 MB/s direkt (**rund 58–71 % weniger**). Das Limit hängt vor allem von VPN-Anbieter und -Server ab; an einer normalen Heimleitung (≤ 1 Gbit/s) fällt der Unterschied kaum ins Gewicht ([Benchmarks](../Downloader/Sabnzbd%20vs%20NZBGet.md#sabnzbd-vs-nzbget-performance-vergleich--systemarchitektur)). |
| **Kosten** | **0 €** (kein VPN-Abonnement erforderlich). | Kosten für einen VPN-Anbieter (z. B. Mullvad, ProtonVPN). |
| **Sichtbarkeit gegenüber ISP** | ISP sieht Datenaustausch mit News-Server-IP (Inhalte & Dateinamen bleiben unsichtbar). | ISP sieht ausschließlich verschlüsselten UDP-Traffic zum VPN-Server. |
| **Schutz vor ISP-Drosselung** | Abhängig vom ISP; einige Anbieter drosseln Usenet-Traffic in Stoßzeiten. | Wirksam: ISP kann Usenet-Pakete nicht identifizieren oder drosseln. |
| **Indexer-Anfragen (Prowlarr)** | Laufen über deine reguläre Heim-IP. | Laufen über die externe VPN-IP. |

---

### Welcher Weg ist der richtige für dich?

* **Wähle Direktanbindung (Ohne VPN), wenn:**
  * Du maximale Übertragungsraten und minimale Systemkomplexität anstrebst.
  * Dein Internetanbieter keine gezielten Drosselungen für Usenet-Ports vornimmt.
  * Du auf ein zusätzliches monatliches VPN-Abonnement verzichten möchtest.
  * *Hinweis:* Du kannst in diesem Fall den Gluetun-Schritt überspringen! Wenn du auch keinen Fernzugriff von unterwegs benötigst, überspringst du ebenso Tailscale ([Kapitel 4.3](#43-optional-tailscale-dienst-auf-dem-host-system-hinzufügen)) und betreibst den Stack als reines, lokales Minimal-Setup im eigenen Heimnetzwerk.

* **Wähle VPN (Gluetun), wenn:**
  * Du deinen gesamten Usenet- und Indexer-Traffic gegenüber deinem Provider vollständig maskieren möchtest.
  * Du restriktives ISP-Traffic-Shaping zuverlässig umgehen willst.
  * Du den integrierten DNS- und Kill-Switch-Schutz von Gluetun nutzen möchtest.

---

## 4.2 Optional: Das Netzwerk sichern mit Gluetun

Wenn du dich für den Betrieb mit VPN entschieden hast, binden wir den Container **Gluetun** ein. Gluetun ist ein spezialisierter, extrem schlanker VPN-Client für Docker mit integriertem Kill-Switch.

### WireGuard vs. OpenVPN im Vergleich
* **WireGuard:** Direkt in den Linux-Kernel integriert. Bietet hohen Durchsatz bei minimaler Prozessorlast, besonders empfehlenswert für sparsame Hardware wie den Raspberry Pi 5 oder Mini-PCs.
* **OpenVPN:** Klassisches, weit verbreitetes Protokoll im Userspace. Erzeugt bei hohen Bandbreiten (ab 200–300 Mbit/s) spürbare CPU-Last.

---

### Projektverzeichnis & `.env` vorbereiten

Bevor wir den Dienst in der `docker-compose.yml` definieren, legen wir das Projektverzeichnis an. Der Guide nutzt durchgehend **`~/usenet-kompass`** – dasselbe Verzeichnis, das auch der Installer verwendet:

```bash
mkdir -p ~/usenet-kompass
cd ~/usenet-kompass
```

Alle persönlichen Werte (Benutzer-IDs, Pfade, Ports und VPN-Zugangsdaten) stehen in der `.env` (siehe [3.2 Konfigurationsverwaltung](Docker%20Compose%20Stack.md#32-konfigurationsverwaltung-env--log-rotation)). Lade die Vorlage herunter und ermittle deine `PUID` und `PGID`:

```bash
# Vorlage für die Umgebungsvariablen holen
curl -fsSL https://raw.githubusercontent.com/KAiSER086/Usenet-Kompass/main/.env.example -o .env

# PUID (uid) und PGID (gid) notieren und in der .env eintragen
id
nano .env

# docker-compose.yml erstellen
nano docker-compose.yml
```

---

### Gluetun mit WireGuard einrichten

Füge folgenden Block in deine `docker-compose.yml` ein. Die Werte kommen aus deiner `.env` – trage dort die WireGuard-Konfigurationsdaten deines VPN-Anbieters ein (z. B. Mullvad, ProtonVPN, IVPN, NordVPN, Custom):

```yaml
services:
  gluetun:
    image: qmcgaw/gluetun:latest
    container_name: gluetun
    cap_add:
      - NET_ADMIN
    devices:
      - /dev/net/tun:/dev/net/tun
    environment:
      - VPN_SERVICE_PROVIDER=${VPN_SERVICE_PROVIDER:-mullvad} # z. B. mullvad, protonvpn, ivpn, custom
      - VPN_TYPE=${VPN_TYPE:-wireguard}
      - WIREGUARD_PRIVATE_KEY=${WIREGUARD_PRIVATE_KEY} # Pflicht: in der .env eintragen
      - WIREGUARD_ADDRESSES=${WIREGUARD_ADDRESSES} # Deine zugewiesene WireGuard-IP (.env)
      - SERVER_COUNTRIES=${SERVER_COUNTRIES:-Netherlands} # Server-Standort
      - FIREWALL_OUTBOUND_SUBNETS=${FIREWALL_OUTBOUND_SUBNETS:-192.168.178.0/24} # Dein Heimnetz (an dein Subnetz anpassen)
      - TZ=${TZ:-Europe/Berlin}
      - PUID=${PUID:-1000} # aus der .env (id -u)
      - PGID=${PGID:-1000} # aus der .env (id -g)
    ports:
      # Port-Mappings für alle Dienste, die über Gluetun getunnelt werden
      - "${PORT_SABNZBD:-8080}:8080" # SABnzbd WebUI
      - "${PORT_NZBGET:-6789}:6789" # NZBGet WebUI
      - "${PORT_RADARR:-7878}:7878" # Radarr WebUI & API
      - "${PORT_SONARR:-8989}:8989" # Sonarr WebUI & API
      - "${PORT_PROWLARR:-9696}:9696" # Prowlarr WebUI & API
    volumes:
      - ${CONFIG_DIR:-./config}/gluetun:/gluetun
    restart: unless-stopped
```

> [!TIP]
> **Warum `${…}` statt fester Werte?**
> Sensible Schlüssel wie `WIREGUARD_PRIVATE_KEY` gehören nicht in die `docker-compose.yml`, sondern in die `.env` (siehe [3.2 Konfigurationsverwaltung](Docker%20Compose%20Stack.md#32-konfigurationsverwaltung-env--log-rotation)). Docker Compose setzt die Werte beim Start automatisch ein; steht hinter `:-` ein Wert, wird er genutzt, falls die Variable in der `.env` fehlt. Alle weiteren Snippets im Guide folgen diesem Prinzip.

> **Wichtig für die Kommunikation mit deinem Heimnetz:**
> * **Eingehend (Weboberflächen):** Die Webinterfaces erreichst du aus dem LAN – und per Tailscale – über die `ports`-Freigaben von Gluetun. Dafür ist keine weitere Einstellung nötig; Gluetun beantwortet eingehende Verbindungen automatisch über das lokale Netz.
> * **Ausgehend (Container → Heimnetz):** Die Firewall von Gluetun blockiert alle Verbindungen, die die Container hinter Gluetun *selbst aufbauen* und die nicht durch das VPN laufen. Mit `FIREWALL_OUTBOUND_SUBNETS=192.168.178.0/24` erlaubst du ihnen, Geräte in deinem Heimnetz zu erreichen – z. B. ein NAS, einen Jellyfin auf einem anderen Rechner oder deinen Router. Nutzt dein Heimnetz einen anderen IP-Bereich (z. B. `192.168.1.0/24` oder `10.0.0.0/24`), passe den Wert an.
>
> *(Beides haben wir mit einem Test-Stack geprüft: Ohne die Variable bleiben die Weboberflächen aus LAN und Tailscale erreichbar, aber Sonarr kann z. B. den Router im Heimnetz nicht mehr ansprechen.)*

<details>
<summary><b>Fallback: Du möchtest trotzdem den "alten Onkel" OpenVPN nutzen? (Klick hier)</b></summary>

Falls dein VPN-Anbieter tatsächlich kein WireGuard unterstützt, kannst du die Umgebungsvariablen wie folgt auf OpenVPN anpassen:

```yaml
    environment:
      - VPN_SERVICE_PROVIDER=dein-vpn-provider
      - VPN_TYPE=openvpn
      - OPENVPN_USER=dein-benutzername
      - OPENVPN_PASSWORD=dein-passwort
      - SERVER_COUNTRIES=Netherlands
```
</details>

---

### VPN-Verbindung testen

Überprüfe nach dem Start, ob Gluetun erfolgreich verbunden ist und deine öffentliche IP-Adresse maskiert wird:

```bash
# Container starten
docker compose up -d

# Gluetun meldet die öffentliche IP nach erfolgreichem Verbindungsaufbau selbst im Log
docker logs gluetun 2>&1 | grep -i "public ip"

# Alternativ direkt abfragen (das Gluetun-Image enthält wget, aber kein curl)
docker exec gluetun wget -qO- https://ipinfo.io/ip

# Zum Vergleich: deine echte öffentliche IP (auf dem Host ausführen)
curl -s https://ipinfo.io/ip
```

Die IP aus Gluetun muss zu deinem VPN-Anbieter gehören und darf **nicht** mit deiner echten öffentlichen IP übereinstimmen.

---

## 4.3 Optional: Tailscale-Dienst auf dem Host-System hinzufügen

> [!NOTE]
> **Reiner Heimnetz-Betrieb?**  
> Wenn du deine Medien und Webinterfaces ausschließlich zu Hause im lokalen WLAN/LAN nutzen möchtest und keinen Zugriff von unterwegs benötigst, ist dieser Schritt **vollständig optional**. Du kannst Tailscale einfach überspringen und direkt mit [Kapitel 5.0 (Usenet Downloader)](../Downloader/Sabnzbd%20vs%20NZBGet.md) fortfahren. Alle Webinterfaces erreichst du lokal ganz normal über die IP-Adresse deines Servers (z. B. `http://192.168.178.50:8080`).

Nachdem das Netzwerk steht, richten wir bei Bedarf den sicheren Fernzugriff ein. Tailscale installieren wir direkt auf dem Host-System. So kannst du zuverlässig auf den Server zugreifen, ohne dass es zu Routing-Konflikten mit Docker oder Gluetun kommt.

**Tailscale installieren:** Öffne ein Terminal auf deinem Host-System und führe folgenden Befehl aus:

```bash
curl -fsSL https://tailscale.com/install.sh | sh
```

Dieses Skript erkennt deine Linux-Distribution automatisch und installiert die notwendigen Pakete.

**Tailscale starten und authentifizieren:** Gib anschließend den folgenden Befehl ein, um den Tailscale-Dienst zu starten und ihn mit deinem Konto zu verknüpfen:

```bash
sudo tailscale up
```

In der Terminal-Ausgabe wird ein Authentifizierungs-Link angezeigt. Öffne diesen in deinem Webbrowser, um das Gerät in deinem Tailscale-Konto freizugeben.

### Verbindung zum Mesh-VPN herstellen

Nachdem dein Server Teil des Mesh-VPNs ist, verbindest du deine Endgeräte (Smartphone, Tablet, Laptop):

1. **Tailscale-App installieren:** Lade die offizielle Tailscale-App aus dem App Store / Google Play Store oder von der [Tailscale-Website](https://tailscale.com/download) herunter.
2. **Anmelden:** Öffne die App und melde dich mit demselben Konto an.

Sobald du verbunden bist, kannst du über die private **Tailscale-IP-Adresse** deines Servers jederzeit von überall sicher auf deine Webinterfaces (SABnzbd, Sonarr, Radarr, Jellyfin etc.) zugreifen.

---

### Gluetun & Tailscale: Wann muss `100.64.0.0/10` freigegeben werden?

**Für den Zugriff auf deine Weboberflächen per Tailscale: gar nicht.** Eingehende Verbindungen über die Ports von Gluetun funktionieren auch ohne zusätzliche Freigabe.

Tailscale vergibt Adressen aus dem CGNAT-Bereich **`100.64.0.0/10`** (`100.64.0.0` bis `100.127.255.255`). Diesen Bereich brauchst du bei `FIREWALL_OUTBOUND_SUBNETS` nur, wenn Container **hinter Gluetun** selbst Geräte in deinem Tailnet erreichen sollen – z. B. Sonarr/Radarr, die auf ein NAS oder einen Jellyfin-Server zugreifen, der nur per Tailscale erreichbar ist:

```env
FIREWALL_OUTBOUND_SUBNETS=192.168.178.0/24,100.64.0.0/10
```

*(Der `install.sh`-Installer trägt den Bereich automatisch ein, wenn du Tailscale aktivierst – das schadet nicht und deckt diesen Fall mit ab.)*

> [!NOTE]
> **SABnzbd über Tailscale:** SABnzbd selbst behandelt Tailscale-Adressen als extern und sperrt sie standardmäßig. Das ist unabhängig von Gluetun und wird über `local_ranges` gelöst – siehe [Kapitel 5.1](../Downloader/Sabnzbd%20vs%20NZBGet.md#dienst-starten-und-webinterface-aufrufen).

---

### Performance-Tuning: DERP-Relays umgehen für Direct Play in Jellyfin

Tailscale ist als **Peer-to-Peer-Mesh** konzipiert – Daten fließen im Idealfall direkt verschlüsselt von deinem Server zum Abspielgerät (Smartphone, Laptop, Apple TV), mit der vollen Upload-Bandbreite deines Heimanschlusses.

#### Das Problem: Gedrosselte DERP-Relays
Kann Tailscale aufgrund von strikten Router-Firewalls oder Mobilfunk-NAT keine direkte UDP-Verbindung aufbauen, schaltet es unbemerkt auf sogenannte **DERP-Relays** (öffentliche Relay-Server von Tailscale) um.
* DERP-Relays sind für SSH oder Web-GUIs ausreichend, aber **auf wenige Mbit/s (oft 2–5 Mbps) künstlich gedrosselt**.
* **Die Folge für Jellyfin:** 1080p- und 4K-Streams puffern endlos, ruckeln oder zwingen Jellyfin zu extremer Qualitätsminderung.

#### 1. Verbindung prüfen (Direct vs. DERP)
Führe auf deinem Server im Terminal folgenden Befehl aus (ersetze `<client>` durch den Namen deines Handys oder Laptops im Tailnet):

```bash
tailscale ping <client>
# oder den Verbindungsstatus aller Geräte anzeigen:
tailscale status
```

* **`via direct <ip>:<port>`** -> **Direktverbindung aktiv!** Ungedrosselt mit der vollen Upload-Bandbreite deines Anschlusses.
* **`via DERP(fra)`** -> **Relay aktiv!** Die Verbindung läuft über einen Relay-Server und wird gedrosselt.

#### 2. Optionale Lösung: Portweiterleitung für UDP 41641 im Router einrichten
Tailscale funktioniert grundsätzlich **ohne** Portweiterleitung – im Zweifel eben über ein DERP-Relay. Landen deine Verbindungen häufig dort, hilft eine einzige Weiterleitung des UDP-Ports, den Tailscale für seinen WireGuard-Tunnel nutzt. Dadurch werden **keine Webinterfaces ins Internet geöffnet**: Der Port nimmt nur verschlüsselte Tailscale-Pakete deiner eigenen, angemeldeten Geräte an.

1. Öffne die Konfiguration deines Heimrouters (z. B. Fritz!Box unter *Internet > Freigaben > Portfreigaben*).
2. Erstelle eine neue Freigabe für deinen Server:
   * **Protokoll:** `UDP`
   * **Externer Port:** `41641`
   * **Interner Port:** `41641`
3. Router-Einstellung speichern.

Sobald der UDP-Port `41641` weitergeleitet wird, können deine Geräte in den meisten Netzen eine Direktverbindung zum Server aufbauen – Streams laufen dann ungedrosselt über Tailscale. *(Hinweis: Hinter einem CGNAT-Anschluss ohne eigene öffentliche IPv4, etwa bei manchen Kabel- und Glasfaseranbietern oder DS-Lite, greift die Weiterleitung nicht; dort hilft meist IPv6.)*

---

| Vorheriges Kapitel | Inhaltsverzeichnis | Nächstes Kapitel |
| :--- | :---: | ---: |
| [**3.0 Docker Stack**](Docker%20Compose%20Stack.md) | [**Inhaltsverzeichnis**](../README.md#inhaltsverzeichnis) | [**5.0 Downloader**](../Downloader/Sabnzbd%20vs%20NZBGet.md) |