# 2.0 Provider und Indexer

## 2.1 Usenet-Provider wählen

Der Usenet-Provider ist der grundlegende Baustein deines Setups. Er gewährt dir Zugang zu den Usenet-Servern und ist somit die Quelle für deine Downloads. Die Wahl des richtigen Providers hängt von deinen individuellen Bedürfnissen ab.

---

### Worauf sollte man bei der Auswahl achten?

* **Retention (Vorhaltezeit):** Die Retention bezeichnet die Zeitspanne, über die der Provider Dateien auf seinen Servern speichert. Je länger die Retention, desto höher die Wahrscheinlichkeit, dass auch ältere Dateien noch vollständig heruntergeladen werden können. Moderne Premium-Provider bieten oft eine Retention von 16+ Jahren (über 6.000 Tage).
* **Geschwindigkeit & Verbindungen:** Die Geschwindigkeit sollte deiner maximalen Internet-Bandbreite entsprechen. Achte zudem auf die Anzahl der gleichzeitig erlaubten Verbindungen (ca. 15–30 reichen für fast alle Leitungen völlig aus).
* **Sicherheit (SSL/TLS):** Stelle sicher, dass der Provider eine verschlüsselte Verbindung (SSL/TLS über Port 563 oder 443) anbietet. Dies schützt deine Privatsphäre, indem es die übertragenen Daten vor deinem Internetanbieter verbirgt.
* **Preis & Deals:** Die Kosten variieren je nach Retention und Vertragslaufzeit. Über spezielle Aktionen liegen gute Flatrates oft bei ca. 2,50–4,00 € pro Monat.
* **Block-Accounts:** Ein Block-Account ist ein einmaliger Kauf eines festen Datenvolumens (z. B. 1 TB oder 2 TB), das nicht verfällt. Er wird meist nicht als Hauptaccount genutzt, sondern dient als **Backup-Lösung** auf einem anderen Server-Netzwerk (Backbone), um eventuell gelöschte Teile nachzuladen.

---

### Warum fehlen manchmal Teile? Takedowns (DMCA & NTD)

Retention allein sagt nicht, ob ein Release noch vollständig ist. Rechteinhaber lassen urheberrechtlich geschützte Uploads gezielt von den Servern entfernen:

* **DMCA (USA):** Löschanfragen nach US-Recht. Betroffen sind vor allem Backbones mit Servern in den USA; dort verschwinden einzelne Artikel oft erst nach einiger Zeit.
* **NTD (Notice and Takedown, EU/Niederlande):** Europäische Variante, die viele Provider mit Servern in den Niederlanden anwenden. Deutsche Rechteinhaber nutzen sie intensiv – deutsche Releases werden deshalb oft **innerhalb weniger Stunden** entfernt.

Ein Takedown löscht meist nur einige Artikel. Fehlen mehr Teile, als die PAR2-Reparaturdaten ersetzen können, scheitert der Download („fehlende Artikel“). Daraus ergeben sich drei Faustregeln:

1. **Backbones mischen:** Unterschiedliche Backbones setzen Takedowns unterschiedlich schnell um. Ein Block-Account auf einem **anderen Backbone** als dein Hauptanbieter kann fehlende Teile oft noch liefern.
2. **Schnell sein:** Sonarr und Radarr greifen neue Releases per RSS automatisch auf – je kürzer die Zeit zwischen Upload und Download, desto geringer das Risiko.
3. **Verschleierte Uploads:** Deutsche Releases werden deshalb häufig mit zufälligen Dateinamen („obfuscated“) gepostet. Nur der Indexer kennt die Zuordnung – ein weiterer Grund, warum gute deutsche Indexer so wichtig sind.

Scheitert ein Download trotzdem, sucht Sonarr bzw. Radarr dank *Failed Download Handling* automatisch ein anderes Release (siehe [FAQ](../FAQ/FAQ.md#problem-download-schl%C3%A4gt-fehl-fehlende-artikel--aborted)).

---

### Bekannte Provider & Deals

Bekannte Anbieter sind beispielsweise **Eweka** (Omicron-Backbone, sehr beliebt in Europa mit herausragender Retention) oder **NewsgroupDirect** (ideal auch für günstige Block-Accounts, eng mit dem UsenetExpress-Netzwerk verbunden). Wichtig ist vor allem, dass Haupt-Provider und Block-Account auf **unterschiedlichen Backbones** laufen – sonst fehlen beim Backup dieselben Teile wie beim Hauptanbieter. Welcher Anbieter zu welchem Backbone gehört, ändert sich gelegentlich; aktuelle Übersichten findest du in den unten verlinkten Quellen.

* Auf Reddit unter [r/usenet](https://www.reddit.com/r/usenet/) findest du eine [Übersicht aktueller Providerdeals](https://www.reddit.com/r/usenet/wiki/providerdeals/).
* Auch [rexum.space](https://rexum.space/p/usenet-provider-deals/) bietet eine regelmäßig gepflegte Liste empfehlenswerter Aktionen.

---

## 2.2 Indexer finden

Ein Indexer ist die Suchmaschine für das Usenet. Da moderne Uploads verschlüsselt und mit kryptischen Dateinamen in Newsgroups gepostet werden, sind Indexer unerlässlich. Sie erstellen und verwalten die **NZB-Dateien**, die dein Downloader zum Rekonstruieren der Downloads benötigt.

### Öffentlich, Privat oder Foren-Boards?

* **Öffentliche Indexer:** Frei zugänglich, aber kaum moderiert: Viele Treffer sind passwortgeschützt, unvollständig oder Fakes. Für automatisierte Setups sind sie daher kaum geeignet.
* **Private Indexer (mit API):** Für automatisierte PVR-Tools (Sonarr, Radarr, Prowlarr) sind private Indexer mit **API-Zugang (Newznab)** essenziell. Sie bieten hohe Zuverlässigkeit, strukturierte Kategorien und saubere Releases.
* **Usenet-Boards (Foren):** Foren-Communities teilen manuell erstellte NZB-Dateien. Sie eignen sich hervorragend für manuelle Suchen nach seltenem deutschem Content, bieten in der Regel jedoch keinen automatisierten API-Zugriff für Sonarr/Radarr.

---

### Empfehlenswerte Indexer

> [!NOTE]
> **Stand: November 2026.** Registrierungsstatus, Preise und Namen von Indexern ändern sich häufig – prüfe die Angaben vor der Anmeldung auf der jeweiligen Seite.

#### Private Indexer mit Fokus auf deutschem Content

* **Treasure-Maps (ehemals SceneNZBs):** Der wichtigste und umfangreichste Indexer für deutsche Produktionen, Synchronisationen und German DL Releases. Die Registrierung ist in der Regel dauerhaft geöffnet.
* **videothek.io:** Etablierter Indexer mit starkem Fokus auf deutschsprachigem Content. Nach einem umfassenden Relaunch bietet die Plattform eine moderne Web-UI und deckt neben Filmen und Serien nun auch Audio-Inhalte (Musik und Hörbücher) ab. Die Registrierung ist offen und er bietet hervorragende Prowlarr- und Newznab-API-Unterstützung.
* **NewzBay:** Spezialisiert auf deutschen Content. Die Registrierung ist meist geschlossen (Zugang nur via User-Invite).
* **NZB.life:** Gute Ergänzung für deutschsprachige Veröffentlichungen.

#### Private Indexer mit Fokus auf internationalem Content

* **NZBGeek:** Sehr große Community, dauerhaft offene Registrierung, moderater VIP-Preis und gute API-Anbindung.
* **DrunkenSlug:** Äußerst beliebter internationaler Indexer mit hoher Trefferquote; öffnet seine Registrierung alle paar Monate für kurze Zeit.
* **NZBFinder:** Exzellenter Allrounder mit großem englischen und europäischem Datenbestand.

#### Deutsche Usenet-Boards (für manuelle Suche)

Zu den bekanntesten deutschen Boards zählen **Fileleechers**, **Sky of Usenet** oder **House of Usenet (HoU)**. Diese erfordern meist geschlossene Registrierungen oder Einladungen und dienen als manuelle Ergänzung zu deinem automatisierten Stack.

---

| Vorheriges Kapitel | Inhaltsverzeichnis | Nächstes Kapitel |
| :--- | :---: | ---: |
| [**1.0 Grundlagen**](../Grundlagen/Grundlagen.md) | [**Inhaltsverzeichnis**](../README.md#inhaltsverzeichnis) | [**3.0 Docker Stack**](../Docker%20Compose%20Stack/Docker%20Compose%20Stack.md) |