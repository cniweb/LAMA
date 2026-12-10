# 🦙 L.A.M.A. Mobile – Flutter-App für Android & iOS

Native Mobile-App (**Flutter / Dart**) für **L.A.M.A. – Leg alle Minuspunkte ab!** innerhalb des LAMA-Monorepos (`mobile/`).

Die App unterstützt alle drei Spielvarianten (**Klassik**, **🎉 Party Edition** und **🦙✨ Crazy Edition**) sowohl im **Online-Multiplayer** (kompatibel mit dem bestehenden Cloudflare-Worker-/Durable-Objects-Backend und Web-Spielern!) als auch im **100 % Offline-Modus gegen KI-Bots**.

---

## ✨ Funktionsumfang

* **Plattformübergreifend (Android & iOS):**
  * App-Name: `L.A.M.A.`
  * Application ID / Bundle Identifier: `name.haeussler.lama`
  * Responsives Spieltisch-Layout von kompakten Smartphones (`320px`) bis zu Tablets & iPads (Hoch- und Querformat) inkl. Safe-Area-Unterstützung und Haptik-Feedback.
* **Alle drei Varianten (1:1 regelkonform zur TypeScript-Engine in `shared/`):**
  * **Klassik** (56 Karten, weiße 1er- & schwarze 10er-Chips)
  * **🎉 Party Edition** (Pluskarten `1+`–`6+` mit Extrazug, pinkes Joker-Lama, pinke 20er-Chips)
  * **🦙✨ Crazy Edition** (65 Karten inkl. goldenem Lama `GL` sowie Aktionskarten `Skip`, `Zieh 2` und `Gift`)
* **Cross-Play Online-Multiplayer:** Echtzeit-Synchronisation über WebSockets mit exponentiellem Reconnect-Backoff, App-Lifecycle-Pause/Resume und persistenter `sessionId`.
* **Offline gegen KI-Bots:** Lokale Partien gegen 1 bis 5 clevere KI-Gegner ohne Netzwerkverbindung.

---

## 🛠 Voraussetzungen (Prerequisites)

* **Flutter SDK:** Stabile Version (Dart SDK `^3.4.0`, empfohlen Flutter `>= 3.22.0`)
* **Android-Entwicklung:**
  * Android Studio oder Android Command-Line Tools (Android SDK API 21+, Java 17)
  * Android Emulator oder physisches Android-Gerät mit aktiviertem USB-/WLAN-Debugging
* **iOS-Entwicklung (nur unter macOS):**
  * Xcode 15+ inkl. iOS Simulator (Mindestversion iOS 13.0)
  * CocoaPods (`sudo gem install cocoapods` oder `brew install cocoapods`)
* **Optional für lokales Multiplayer-Backend:**
  * Node.js 22+ & npm im Repository-Root (`npm install` und `npm run dev:worker`)

Prüfe deine lokale Umgebung mit:

```bash
flutter doctor -v
```

---

## 🚀 Installation & Start (Android & iOS)

Wechsle in das `mobile`-Verzeichnis und installiere die Dart-/Flutter-Abhängigkeiten:

```bash
cd mobile
flutter pub get
```

### Statische Analyse & Tests ausführen

```bash
flutter analyze
flutter test
```

### Auf Android starten & bauen

```bash
# Im Android Emulator oder auf angeschlossenem Android-Gerät starten:
flutter run -d android

# Debug- / Release-APK oder Play-Store App-Bundle bauen:
flutter build apk --debug
flutter build apk --release
flutter build appbundle --release
```

### Auf iOS starten & bauen (macOS)

```bash
# Einmalig (bzw. nach Plugin-Änderungen) CocoaPods installieren:
cd ios && pod install && cd ..

# Im iOS Simulator oder auf iPhone/iPad starten:
flutter run -d ios

# Release-Archiv (.ipa) für TestFlight / App Store bauen:
flutter build ipa --release
```

---

## 🌐 Backend-Verbindung: Cloudflare Worker vs. Lokales `wrangler dev`

Auf dem Startbildschirm der App lassen sich über **Server-Einstellungen** (gespeichert via `shared_preferences` im `ServerConfigStore`) jederzeit das Ziel-Backend und Schnellauswahl-Presets wechseln:

### 1. Produktiver Cloudflare Worker (Online / Cross-Play mit Web-App)

* Hinterlege die HTTPS-Basis-URL deines deployten Cloudflare Workers (z. B. `https://lama.<deine-subdomain>.workers.dev` bzw. deine Custom Domain).
* Die App nutzt `POST <baseUrl>/api/room/create` zum Erstellen neuer Räume und öffnet automatisch eine verschlüsselte `wss://`-WebSocket-Verbindung zum Durable Object des Raums.
* Web-Spieler im Browser und Mobile-Spieler in der App können nahtlos im selben Raum zusammenspielen!

### 2. Lokale Entwicklung mit `wrangler dev`

Starte im Monorepo-Root zuerst das gebaute Frontend + lokalen Cloudflare Worker auf Port `8787`:

```bash
# Im Root des LAMA-Repositories:
npm run build
npm run dev:worker
```

Wähle anschließend in den Server-Einstellungen der App die passende lokale Adresse:

| Zielgerät | Server-URL in der App | Technischer Hintergrund |
| :--- | :--- | :--- |
| **Android Emulator** | `http://10.0.2.2:8787` | `10.0.2.2` zeigt im Android Emulator auf `127.0.0.1` des Host-Rechners. Cleartext-HTTP ist über `res/xml/network_security_config.xml` erlaubt. |
| **iOS Simulator** | `http://localhost:8787` | Der iOS Simulator teilt sich den Netzwerk-Stack des Macs. Lokales HTTP ist via `NSAllowsLocalNetworking` in `ios/Runner/Info.plist` freigegeben. |
| **Echtes Gerät im WLAN** | `http://<LAN-IP>:8787` | Starte Wrangler mit `npx wrangler dev --ip 0.0.0.0 --port 8787` (in `worker/`) und trage die lokale WLAN-IP deines Entwicklungsrechners ein (z. B. `http://192.168.178.42:8787`). |

> **Hinweis zur Sitzungswiederherstellung (`sessionId`):** Genau wie im Web-Client erzeugt die App beim ersten Start eine kryptografisch zufällige UUID v4 und speichert sie lokal. Bei kurzem Netzwechsel oder App-Hintergrundwechsel übernimmt der Server deinen bestehenden Spieler-Slot automatisch wieder.

---

## 🔗 Deep Links & Raum-Einladungen (`lama://`)

Beim Beitreten eines Raums akzeptiert das Eingabefeld sowohl reine Raum-Codes als auch kopierte Einladungslinks:

* **4-stelliger Raum-Code:** `ABCD` (Groß-/Kleinschreibung egal)
* **Web-Einladungslink:** `https://<worker-url>/?room=ABCD`
* **Nativer App-Deep-Link:** `lama://room/ABCD` oder `lama://room?code=ABCD`

Das Custom-URL-Schema `lama://` ist nativ auf beiden Plattformen registriert:

* **Android (`android/app/src/main/AndroidManifest.xml`):** `<data android:scheme="lama" android:host="room" />`
* **iOS (`ios/Runner/Info.plist`):** `CFBundleURLTypes` mit `CFBundleURLSchemes = ["lama"]`

### Deep Links lokal testen

```bash
# Android Emulator / Gerät via ADB:
adb shell am start -W -a android.intent.action.VIEW -d "lama://room/ABCD" name.haeussler.lama

# iOS Simulator (macOS):
xcrun simctl openurl booted "lama://room/ABCD"
```

Über den **Teilen-Button** im Raum-Header (via `share_plus` / Zwischenablage) kannst du den Raum-Code samt Beitrittslink direkt per Messenger an Mitspieler verschicken.

---

## 🤖 Offline-Modus gegen KI-Bots

Kein Netz im Zug oder Flugzeug? Im Modus **„Offline gegen KI-Bots“** läuft eine vollständige, lokale Instanz der LAMA-Spielengine (`OfflineBotGameController`) direkt auf dem Gerät:

* **1 bis 5 KI-Gegner** frei wählbar (*Alpaka Anna*, *Lama Leo*, *Vicuña Vicky*, *Guanako Gerd*, *Puma Pia*).
* **Volle Varianten-Unterstützung:** Klassik, Party Edition und Crazy Edition funktionieren zu 100 % offline.
* **Smarte Bot-Entscheidungen:** Die KI-Gegner priorisieren das Ablegen hoher Minuspunkte (`GL` > `PL` > `L` > `6`…`1`), nutzen Plus- und Aktionskarten (`Skip`, `Zieh 2`, `Gift`) taktisch, wägen Nachziehen gegen Aussteigen anhand ihrer aktuellen eindeutigen Minuspunkte ab und geben bei leerer Hand automatisch ihren wertvollsten Chip (`pink 20` > `schwarz 10` > `weiß 1`) zurück.

---

## 📁 Projektstruktur (`mobile/`)

* `pubspec.yaml` / `analysis_options.yaml` – Paketkonfiguration & Linter-Regeln (`flutter_lints`)
* `lib/models/` – Datenmodelle, Kartentypen (`CardValue`), Varianten & `GameSessionController`-Vertrag
* `lib/engine/` – Reine Dart-Portierung der LAMA-Regel-Engine & `OfflineBotGameController`
* `lib/network/` – REST-Client (`LamaApiClient`), WebSocket-Controller (`OnlineGameController`) & `ServerConfigStore`
* `lib/theme/`, `lib/screens/`, `lib/widgets/` – Responsives Flutter-UI, Spielkarten, Modals & Animationen
* `test/` – Unit- & Widget-Tests (`engine_test.dart`, `network_test.dart`, `widget_test.dart`)
* `android/` & `ios/` – Native Plattform-Projekte (`name.haeussler.lama`)
