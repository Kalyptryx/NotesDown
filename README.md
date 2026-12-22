# Notizraum

Eine native iPad-Notizbuch-App mit einer interaktiven Website und installierbarer Web-App.

## Website und Web-App

`index.html` ist die Website und lässt sich auch direkt im Browser öffnen. Die Startansicht enthält einen Ordner **Vorschau** mit einem Notizbuch und 23 Showcase-Seiten. Beim Aktualisieren wird eine ältere Demo-Bibliothek auf dieses Showcase umgestellt; eigene, nicht als Demo erkannte Ordner und Notizbücher bleiben erhalten.

Die Website kann als Web-App installiert werden: Auf iPhone und iPad in Safari „Teilen“ und „Zum Home-Bildschirm“ wählen. Auf Android in Chrome „App installieren“ oder „Zum Startbildschirm hinzufügen“ verwenden. Auf Desktop-Browsern das Installationssymbol in der Adressleiste oder den Eintrag „App installieren“ im Browsermenü auswählen. Der erste Aufruf muss online erfolgen; anschließend kann die App offline starten. Notizen bleiben lokal im jeweiligen Browser und werden nicht automatisch zwischen Geräten synchronisiert.

### Auf GitHub Pages veröffentlichen

Der Workflow `.github/workflows/deploy-pages.yml` veröffentlicht die Website nach einem Push auf `main` und kann auch manuell gestartet werden. Im GitHub-Repository unter **Settings → Pages → Build and deployment** als Quelle **GitHub Actions** auswählen. Nach dem erfolgreichen Workflow-Lauf ist die Website unter `https://kalyptryx.github.io/NotesDown/` erreichbar.

- iPad-artige Dokumentübersicht mit Seitenleiste, farbigen Ordnern und Cover-Kacheln; die simulierte Statusleiste ist entfernt, im Editor bleiben Dokument-Tabs und Zeichenwerkzeuge sichtbar.
- Eigenständige, an Goodnotes orientierte Oberflächen: ruhige Bibliotheksflächen, klare Dokument-Cover, blaue Stiftwerkzeuge, helle aktive Werkzeuge und schwebende Werkzeugmenüs. Die Papierseite passt sich auf schmalen Bildschirmen an. Die Muster beruhen auf der [Werkzeugleisten-Anpassung](https://support.goodnotes.com/hc/en-us/articles/8900755183631-Customize-the-toolbar), der [Lasso-Auswahl](https://support.goodnotes.com/hc/en-us/articles/7353695644175-Select-Move-and-Edit-Content-With-the-Lasso-Tool) und der [Dokumentenbibliothek](https://support.goodnotes.com/hc/en-us/articles/15303674514191-Organize-folders-and-documents-in-Goodnotes); Goodnotes-Logos und Originalgrafiken werden nicht verwendet.
- Verschachtelte, farbige Ordner mit Symbolen sowie anpassbare Notizbücher mit Cover.
- Mehrere geöffnete Notizbücher als Tabs, Seitenleiste, Home-Schaltfläche und Seitenwechsel per Wischgeste; am Heftende kündigt eine kurze Blatt-Animation das neue Blatt an. „+“ öffnet ein Einfüge-Menü mit Vor-/Nach-/Letzte-Seite-Auswahl, der aktuellen und zuletzt verwendeten Papiervorlagen, einer Gesamtübersicht sowie Aktionen für Bild, Foto, Scan-Foto und PDF-Import.
- Bilder, Fotos und Scan-Fotos, die über „Seite hinzufügen“ eingefügt werden, bilden eine eigene randlose Seite im Originalseitenverhältnis. Sie sind keine verschiebbaren Bildobjekte und lassen sich nur durch Löschen der Seite entfernen.
- Verschiebbare Bilder liegen unter der Zeichenebene; Stiftstriche bleiben auch beim Verschieben eines Bildes darüber. Ein einfacher Klick oder Tipp hebt eine Auswahl im Lasso-Modus nicht auf; eine neue Umrandung ersetzt die Auswahl, und „Auswahl aufheben“ leert sie ausdrücklich.
- Eine Papiergalerie mit großen Blattvorschauen, A0–A8, Hoch-/Querformat sowie Papier- und Linienfarben. Sie enthält logarithmisches und halblogarithmisches Raster, liniert mit rechtem Rand, Notenpapier und einen Zahlenstrahl mit einstellbarem Bereich, Schritt und Unterteilungen. Notizbücher zeigen Cover und Papier direkt beim Erstellen.
- A0–A8 im Hoch- und Querformat, eigene Papier- und Linienfarben sowie durchgezogene, gestrichelte und gepunktete Linien.
- Am Seitenformat skalierende Papiermuster und Striche (ohne die Seite selbst zu skalieren) sowie Blanko-, linierte, karierte, gepunktete, Cornell-, Noten-, Planer- und isometrische Vorlagen.
- Werkzeuggruppen für Text, Stifte, Radierer, Bilder, Laserpointer und Formen. Die Vorschau verarbeitet koaleszierte Stiftpunkte, glättet Striche und nutzt verfügbare Druckdaten für die Stiftprofile; bei Maus-Eingabe gilt ein gleichmäßiger Druck. Auf dem iPad übernimmt PencilKit die native Apple-Pencil-Druck- und Stiftprofilverarbeitung.
- Die Editor-Werkzeugleiste ist eine einzelne blaue Symbolleiste; Werkzeuge lassen sich ausblenden und neu anordnen, wobei das Lasso fest an erster Stelle bleibt. Ausgeblendete Werkzeuge sind über ein eigenes Overflow-Menü erreichbar. Zusatzaktionen liegen im Drei-Punkte-Menü; App-Einstellungen sind separat in der globalen Navigation erreichbar. Seitenübersicht und Suche sind direkt erreichbar; Seiten und Gliederung sind getrennte Unteransichten. Seitenminiaturen zeigen Papiermuster, Zeichnungen und Textinhalte. Rückgängig/Wiederholen und die Werkzeug-Untergruppe stehen auf einer Höhe. Drei dauerhaft sichtbare Strichstärken öffnen bei Auswahl den fein abgestuften Dickenregler, ohne die Strichmuster zu ersetzen. Sticker lassen sich als transparente, vorgefertigte Motive einfügen und anschließend per Auswahl verschieben oder skalieren.
- „Papier ändern“ öffnet dieselbe große Live-Papiergalerie wie die Vorlagenübersicht; das Blatt wird vor dem Anwenden in Original-Proportionen dargestellt.
- Lasso-Auswahl mit Verschieben/Skalieren, Kopieren, Duplizieren, Löschen, Umfärben und Speichern wiederverwendbarer Elemente; Formerkennung nach kurzem Halten sowie Apple-Pencil-Kritzeln zum Löschen (im Stift-Menü einstellbar).
- Geometrische und 3D-Formen, Lineal/Geodreieck-Overlay, beschriftbarer Graphmodus und eine Gliederung für schnelle Seitensprünge.
- Verschiebbare Haftnotizen, aufdeckbares Lern-Tape, ein-/ausblendbare Ebenen und lokale Seitenkommentare.
- Textdokumente, vergrößerbare Whiteboards und Karteikartensätze mit CSV-/TSV-Import und Wiederholungsintervallen.
- Seiten duplizieren, sortieren, mit Lesezeichen markieren oder in einen wiederherstellbaren Papierkorb verschieben; Favoriten für Ordner und Notizbücher sowie eine Bibliothekssuche für Titel und getippten Text.
- Textfelder mit Schriftfamilie, Größe, Farbe, Fett/Kursiv/Unterstreichung/Durchstreichung und Absatzausrichtung; Bilder aus der Lasso-Auswahl in 90°-Schritten drehen.
- Lokale Seitenkommentare lassen sich bearbeiten, erledigen/wieder öffnen und löschen.
- Lokale Audioaufnahme (Mikrofonzugriff erst nach Start), Lern-Timer, Tastaturkürzel, Zwei-Finger-Verschieben und -Zoom sowie optionales Fingerzeichnen (standardmäßig deaktiviert; unter „Stift- & Fingereingabe“) und Wiederherstellung älterer Sicherungsdateien.
- Einstellbares Blättern horizontal oder vertikal per Touch-Wischgeste, animiertes Anlegen einer Seite am Heftende, Seitenzähler und PDF-Export einzelner Seiten oder des ganzen Dokuments.
- Notizbuch-Erstellung mit Cover-/Papier-Galerie, großen Live-Vorschauen, zwölf Coverfarben und 16 gestalteten Covervorlagen. Das Neu-Menü bietet direkte Wege zu Notizbuch, Textdokument, Whiteboard und Karteikartensatz.
- Weitere Vorlagen lassen sich bei [PaperGens](https://papergens.com/en/templates) herunterladen und als PDF importieren.

Ordner, Notizbücher, Zeichnungen, Lernkarten und Einstellungen werden lokal im Browser gespeichert. Über „Bibliothek sichern“ lässt sich eine wiederherstellbare `.nrbackup`-Datei exportieren und später importieren. Der Export ist auf 4 MB begrenzt; verfügbare PDFs werden eingebettet. Ein importiertes PDF ist in der Website nur für die aktuelle Sitzung verfügbar; nach einem Neuladen muss es erneut importiert werden. Audioaufnahmen unterliegen dem Speicherlimit des Browsers.

## Funktionsabgleich (ohne KI)

Die Showcase-Seiten führen die Kernbereiche der übermittelten Funktionsliste vor. Das ist keine Behauptung, dass jede dort genannte Funktion vollständig implementiert ist:

- **Vorhanden in der Browser-Vorschau:** Stift/Radierer, Stift-Kritzellöschen, Formerkennung, Lasso, Formen, Papierarten und -formate, formatabhängige Muster-/Strichskalierung, Ordner/Notizbücher, Seitenverwaltung mit Miniaturen, Gliederung/Lesezeichen, Lineal/Geodreieck, Graphen, Haftnotizen/Ebenen/Tape, Bilder, getippte Textfelder, Lernkarten, lokale Kommentare/Audioaufnahme/Timer, Zwei-Finger-Verschieben und -Zoom, optionales Fingerzeichnen sowie PDF-Druck.
- **Teilweise oder eingeschränkt:** PDF-Import gilt nur für die aktuelle Browser-Sitzung; Textformatierung, Planner, Lernmodi und zusätzliche Dokumenttypen sind vereinfachte Vorschauen. Ein Scan-Foto wird als neue Seite eingefügt, aber automatische Randerkennung, Zuschneiden und Mehrseiten-Scan fehlen. Die Suche findet Seitentitel, Gliederungen, Textfelder, Notizen und Kommentare, aber keine Handschrift oder Scan-Inhalte. Audio wird lokal aufgenommen, aber nicht transkribiert. Bildbearbeitung beschränkt sich auf Verschieben, Skalieren und Drehen ausgewählter Bilder.
- **Nicht enthalten:** Dokumentenscan und OCR/Handschrift-Suche, Handschrift-zu-Text, native Goodnotes-Dateien, JSON-/Seitenbild-Export, Cloud-Synchronisierung, Freigabelinks sowie Echtzeit-Zusammenarbeit. Die Fotoaktion öffnet lediglich die Geräte-Kamera/Dateiauswahl; sie simuliert keinen Dokumentenscan.

Die Website arbeitet bewusst ohne KI. Die zusätzlichen Dokumentmodi und Lernwerkzeuge sind Vorschaufunktionen; die native iPad-App bietet noch nicht denselben Funktionsumfang.

## Nativer Portierungsstand

Die native App enthält neben der SwiftUI-/PencilKit-Basis eine durchsuchbare Bibliothek mit Favoriten, eine Seitenübersicht mit Miniaturen, Seitenverwaltung, erweiterte Papiergalerien, visuelle Coverauswahl, Seitenkommentare und Lerntimer. Hinzugekommen sind native Textdokumente, vergrößerbare Whiteboards, Karteikarten mit CSV-/TSV-Import und Wiederholungsintervallen, Haftnotizen, Lern-Tape, Sticker, Stiftebenen mit Sichtbarkeit/Sperre sowie ein Bibliotheksbackup im Format `.nrbackup`. Pro Seite lassen sich Audioaufnahmen lokal aufzeichnen und wiedergeben; Audio wird im Bibliotheksbackup mitgesichert. Textfelder unterstützen Schriftfamilie, Größe, Farbe, Fett/Kursiv/Unterstreichen/Durchstreichen und Ausrichtung. Der native VisionKit-Dokumentenscanner erkennt und beschneidet Seiten, unterstützt Mehrseitenscans und fügt die Scanbilder als neue Seiten ein. Die lokale Vision-Texterkennung kann Handschrift und Scan-Seiten indizieren; erkannter Text ist durchsuchbar und kann als Textfeld eingefügt werden. Bilder können verschoben, mit zwei Fingern skaliert und gedreht oder entfernt werden. Das PencilKit-Lasso wählt Striche und Formen aus und unterstützt die systemseitige Verschiebe-/Skalierinteraktion. Lesezeichen lassen sich seitenweise setzen und öffnen; die Seitenübersicht unterstützt Mehrfachauswahl zum Duplizieren, Löschen und PDF-Export. Die Erkennungsqualität hängt von Schriftbild und Sprache ab.

Noch nicht nativ portiert oder nur teilweise umgesetzt sind unter anderem echtes Note Replay mit zeitlich synchronisierter Handschrift, gespeicherte wiederverwendbare Elemente, zuschneiden/umfangreiche Bildbearbeitung, PDF-Lesezeichen und bearbeitbarer PDF-Export. Das PencilKit-Lasso wählt nur Striche und Formen; es unterstützt hier noch keine app-eigene Kopier-/Umfärb-/Elementbibliothek für beliebige Objekte. Die App bleibt auf Wunsch lokal auf dem iPad; Synchronisierung, Freigabelinks und Zusammenarbeit werden nicht eingebaut. Die Handschrifterkennung nutzt Apples lokale Vision-Texterkennung und ist keine garantierte Transkription jeder Handschrift. Whiteboards sind eine große, aber begrenzte Arbeitsfläche; die Audioaufnahme ist nicht mit der Handschrift-Wiedergabe synchronisiert. Die native App hat daher weiterhin keine Funktionsparität zur Browser-Vorschau. Ein iOS-Build muss auf macOS mit Xcode ausgeführt und vor dem Einsatz geprüft werden.

## Android-App erstellen

Der Ordner `android` verpackt die Website in eine Android-WebView. Das ist eine Android-Version der Web-App, kein Port der nativen Swift-/PencilKit-App. Zeichnungen und Bibliothek bleiben lokal im App-Speicher des Geräts.

Mit Android Studio, dem Android SDK und Java 17 oder neuer lässt sich eine Debug-APK unter Windows erstellen:

```powershell
cd android
.\gradlew.bat assembleDebug
```

Die APK liegt anschließend unter `app\build\outputs\apk\debug\app-debug.apk`. Zum direkten Installieren über USB kann Android Debug Bridge verwendet werden:

```powershell
adb install -r app\build\outputs\apk\debug\app-debug.apk
```

Alternativ die APK auf das Android-Gerät kopieren und dort öffnen; Android kann dafür eine Bestätigung zur Installation aus dieser Quelle verlangen. Für eine Veröffentlichung im Play Store muss eine signierte Release-Variante erzeugt werden. Der PDF-Druck und einzelne gerätespezifische Funktionen der Vorschau müssen auf einem Android-Gerät geprüft werden.

## iPad-App starten

`Goodnotes2.xcodeproj` auf einem Mac mit Xcode öffnen. Rust muss installiert sein; vor dem ersten iOS-Build die Apple-Targets ergänzen:

```sh
rustup target add aarch64-apple-ios aarch64-apple-ios-sim
```

Auf Intel-Macs für den iOS-Simulator zusätzlich `x86_64-apple-ios` installieren. Anschließend die App in Xcode auf einem iPad-Simulator oder einem angeschlossenen iPad starten.

Die App-Oberfläche und Apple-Pencil-Eingabe verwenden SwiftUI und PencilKit. Die native App unterstützt unter anderem Gliederungstitel, Einzelseiten-/Heft-PDF-Export, geometrische/3D-Formen und die Umschaltung zwischen horizontalem und vertikalem Blättern. Die Papierdarstellung berücksichtigt Seitenformat, Cornell-Aufteilung und weiche Seitenränder. Die Rust-Static-Library stellt Papiervorlagen, A0–A8-Formate, Titel-/Farbvalidierung und Seitenverwaltung bereit und wird beim Xcode-Build für das gewählte iOS-Ziel kompiliert.

## PaperGens

Die App enthält eigene, lokal gezeichnete Papierlayouts. PaperGens-Vorlagen werden nicht als geschützte Grafiken kopiert: Lade sie dort als PDF herunter und importiere die Datei in der nativen App oder in der Browser-Vorschau.
