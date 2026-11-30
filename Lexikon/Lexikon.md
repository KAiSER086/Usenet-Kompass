# Usenet-Lexikon

## Grundlegende Begriffe

* **Usenet:** Ein dezentrales, weltweites Netzwerk, das den Austausch von Texten und Dateien in Newsgroups ermöglicht. Es ist deutlich älter als das moderne Web.
* **Newsgroup:** Ein themenspezifisches Forum im Usenet, in dem Beiträge und Dateisegmente ausgetauscht werden.
* **Provider:** Ein Dienstleister, der dir gegen Gebühr Zugang zu den News-Servern (NNTP) gewährt. Ohne Provider-Zugang hast du keinen Zugriff auf das Usenet.
* **Backbone:** Das physische Server-Netzwerk im Hintergrund. Mehrere Provider können zum selben Backbone gehören (z. B. Omicron/Eweka, UsenetExpress, Abavia).
* **Indexer:** Eine spezialisierte Suchmaschine für das Usenet, die NZB-Dateien bereitstellt und Suchanfragen für Automatisierungstools via API beantwortet.
* **PVR (Personal Video Recorder):** Sammelbegriff für Automatisierungsanwendungen wie Sonarr und Radarr. Diese überwachen deine Wunschliste, suchen Releases, übergeben sie an den Downloader und benennen fertige Dateien um.

---

## Begriffe rund um Dateien und Downloads

* **NZB-Datei:** Eine XML-Metadatei, die alle notwendigen Informationen (Dateinamen, Teile, Serverorte) enthält, die ein Downloader zum Abrufen und Zusammensetzen einer Datei benötigt.
* **Downloader (SABnzbd / NZBGet):** Die Client-Software, die Dateien über verschlüsselte Verbindungen vom Usenet-Server lädt, repariert und entpackt.
* **Direct Unpack:** Funktion in SABnzbd/NZBGet, bei der Archive bereits während des Herunterladens entpackt werden, um Zeit und Speicherplatz zu sparen.
* **Takedown (DMCA / NTD):** Löschung einzelner Artikel auf Anfrage von Rechteinhabern – DMCA nach US-Recht, NTD (Notice and Takedown) in Europa. Fehlen danach zu viele Teile, kann ein Download nicht mehr repariert werden.
* **Obfuscation (Verschleierung):** Upload mit zufälligen Dateinamen, damit Takedowns den Inhalt schwerer finden. Nur der Indexer kennt die Zuordnung zum echten Titel.
* **Retention (Vorhaltezeit):** Die Zeitspanne, über die ein Provider hochgeladene Dateien auf seinen Servern vorhält. Gute Provider bieten 16+ Jahre Retention (6.000+ Tage).
* **Binärdateien (Binaries):** Alle nicht-reinen Textdateien (Filme, Serien, Software, Archive).
* **PAR2-Dateien (Parität):** Wiederherstellungsdaten, mit denen der Downloader beschädigte oder unvollständige Archive automatisch repariert.
* **RAR-Dateien:** Geteilte Archive, in denen Binärdateien im Usenet verpackt sind. Dein Downloader entpackt diese nach erfolgreichem Download automatisch.

---

## Technische Begriffe

* **VPN (Virtual Private Network):** Verschlüsselt den Internetverkehr und leitet ihn über externe Server um, wodurch deine reale IP-Adresse verborgen wird.
* **WireGuard:** Modernes, extrem schlankes und schnelles VPN-Protokoll mit minimaler CPU-Auslastung.
* **Mesh-VPN (z. B. Tailscale):** Ein privates Punkt-zu-Punkt-VPN-Netzwerk zwischen deinen eigenen Geräten. Es funktioniert ohne Router-Portfreigaben; gelingt keine Direktverbindung, läuft der Verkehr langsamer über Relay-Server. Eine optionale UDP-Weiterleitung (Tailscale: Port 41641) ermöglicht öfter schnelle Direktverbindungen.
* **SSL/TLS-Verschlüsselung:** Verschlüsselt die Verbindung zwischen deinem Downloader und dem Usenet-Server (Standardports: 563 oder 443).
* **Docker & Docker Compose:** Containerisierungsplattform, um Anwendungen samt Abhängigkeiten isoliert und reproduzierbar auszuführen.
* **PUID/PGID (User/Group ID):** Kennungen deines Linux-Benutzers, damit Docker-Container mit den korrekten Dateizugriffsrechten auf deine Festplatte schreiben dürfen.
* **Atomic Move / Hardlink:** Dateisystem-Operation, bei der eine fertige Datei ohne erneutes Schreiben in Millisekunden in den Zielordner verschoben wird.
* **NNTP (Network News Transfer Protocol):** Das Netzwerkprotokoll zur Übertragung von Usenet-Artikeln und Dateien.

---

## Release- und Streaming-Begriffe

* **German DL (Dual Language):** Release mit deutscher und originaler Sprachspur (z. B. Deutsch + Englisch).
* **Custom Formats:** Punktesystem in Sonarr/Radarr (TRaSH Guides), um gezielt nach deutschen Tonspuren, HDR-Formaten oder Releasegruppen zu filtern.
* **Direct Play:** Die Mediendatei wird vom Player 1:1 ohne Belastung des Servers abgespielt.
* **Transkodierung:** Der Server rechnet Video oder Audio in Echtzeit um (z. B. für langsamere Internetverbindungen unterwegs).
* **Remux:** 1:1 verlustfreie Kopie des Original-Videomaterials einer Blu-ray / UHD-Disc ohne Neucodierung. Höchstmögliche Bild- und Tonqualität.
* **BDRip / BluRay:** Von einer Blu-ray neu komprimiertes Release (z. B. 1080p oder 720p).
* **WEB-DL:** Die Videodatei eines Streaming-Anbieters (Amazon, Netflix, Disney+, Apple TV), unverändert gespeichert – ohne erneute Kompression.
* **WEBRip:** Mitschnitt bzw. Neukodierung eines Streams; meist etwas schlechter oder kleiner als ein WEB-DL. Szene-Releases kennzeichnen beides heute oft einheitlich als `WEB`.
* **x264 / AVC:** Klassischer, hochkompatibler Videocodec für HD-Inhalte (1080p SDR).
* **x265 / HEVC:** Moderner Videocodec mit hoher Kompression; Standard für 4K UHD, HDR10, Dolby Vision und kompakte 1080p-Releases.
* **VP9:** Lizenzfreier Videocodec von Google, vor allem auf YouTube und Smart-TVs etabliert; im Usenet kaum vertreten.
* **AV1:** Moderner, extrem effizienter Open-Source-Codec der AOMedia. Für ruckelfreie Wiedergabe auf TVs und Streaming-Boxen ist ein Hardware-Decoder nötig (Geräte ab ~2021, Apple TV 4K erst ab der 4. Generation); starke PCs schaffen AV1 auch per Software.
* **PGS (Presentation Graphic Stream):** Bildbasierte Bitmap-Untertitel von Blu-rays (können auf Smart-TVs Transkodierung durch Einbrennen ins Videobild erzwingen).
* **SRT (SubRip):** Universelles, textbasiertes Untertitelformat für perfektes, ressourcenschonendes Direct Play.
* **Direct Stream:** Das Videobild bleibt unangetastet, lediglich Tonspur oder Containerformat werden in Echtzeit angepasst.
* **MKV (Matroska):** Flexibles Containerformat für Video, mehrere Audiospuren und Untertitel.

---

| Vorheriges Kapitel | Inhaltsverzeichnis | Nächstes Kapitel |
| :--- | :---: | ---: |
| [**9.0 FAQ & Troubleshooting**](../FAQ/FAQ.md) | [**Inhaltsverzeichnis**](../README.md#inhaltsverzeichnis) | [**1.0 Grundlagen**](../Grundlagen/Grundlagen.md) |