# p256check

Prüft, ob in der Zertifikatskette einer Website ein CA-Zertifikat mit ECDSA-P-256-Schlüssel steckt.

Das gilt für Windows, Linux und macOS gleichermassen, denn es geht um die Kette, die der Browser prüft, nicht um das Betriebssystem des Servers. Das Repo enthält deshalb zwei Fassungen mit gleichem Ausgabeformat:

| Plattform | Datei | Voraussetzung |
|---|---|---|
| Linux, macOS, Windows mit Git Bash oder WSL | `p256check.sh` | OpenSSL |
| Windows | `p256check.ps1` | Windows PowerShell 5.1 oder PowerShell 7, kein OpenSSL nötig |

## Hintergrund

Am 4. Dezember 2026 haben Microsoft und das Chrome Root Program angekündigt, dass sie ECDSA-P-256-Schlüssel in CA-Zertifikaten nicht mehr akzeptieren.

| Termin | Wer | Was |
|---|---|---|
| 23.02.2027 | Windows | Vertrauen in P-256-Root-Zertifikate entfällt. Microsoft nennt für Windows nur Roots. |
| 15.03.2027 | Chrome (erwartet ab Version 164) | Blockiert Ketten, in denen ein CA-Zertifikat P-256 nutzt. Roots, Zwischen-CAs und Cross-Zertifikate zählen. Gilt unabhängig vom Ausstellungsdatum. |
| 15.03.2027 | Edge und WebView2 | Gleiche Regel wie Chrome. |

Nicht betroffen ist vorerst der Schlüssel im Serverzertifikat. Chrome behält sich vor, die Regel später auszuweiten.

Quellen:

- [Microsoft Trusted Root Program, Ankündigung vom 4.12.2026](https://github.com/TrustedRootProgram/Program-Requirements/blob/main/Announcements.md)
- [Microsoft Edge Blog, 4.12.2026](https://blogs.windows.com/msedgedev/2026/12/04/post-quantum-certificate-changes-coming-to-microsoft-edge/)
- [Chrome Root Program, Mitteilung vom 4.12.2026](https://groups.google.com/a/ccadb.org/g/public/c/E4M_IG6VT_o)

## Verwendung

Linux, macOS, Git Bash, WSL:

```sh
./p256check.sh www.beispiel.ch
./p256check.sh www.beispiel.ch 8443
./p256check.sh -f kette.pem
```

Windows (PowerShell):

```powershell
.\p256check.ps1 -Server www.beispiel.ch
.\p256check.ps1 -Server www.beispiel.ch -Port 8443
.\p256check.ps1 -Datei kette.pem      # nur PowerShell 7
```

Falls die Ausführung von Skripten gesperrt ist: `powershell -ExecutionPolicy Bypass -File .\p256check.ps1 -Server www.beispiel.ch`

## Ausgabe

Ein Server mit unkritischer Kette:

```
ZERTIFIKAT                 ROLLE   SCHLUESSEL URTEIL
letsencrypt.org            Server  P-256      ok
YE1                        CA      P-384      ok
Root YE                    CA      P-384      ok
ISRG Root X2               CA      P-384      ok

Ergebnis: kein P-256 in den CA-Zertifikaten der Kette.
```

Eine betroffene Kette (lokal erzeugte Testkette):

```
ZERTIFIKAT                 ROLLE   SCHLUESSEL URTEIL
www.beispiel.test          Server  P-256      ok
Test Issuing CA P-256      CA      P-256      BETROFFEN
Test Root CA P-256         CA      P-256      BETROFFEN

Ergebnis: CA mit P-256 in der Kette. Ersatzkette bei der CA anfragen.
```

Eine Zeile mit `CA` und `P-256` ist ein Treffer. Dann bei der CA oder beim Hoster eine Ersatzkette anfragen. Nur das Serverzertifikat zu erneuern, genügt nicht, solange dieselbe CA dahintersteht. Chrome empfiehlt für CA-Ketten P-384 oder RSA ab 3072 Bit.

## Grenzen

- Die Shell-Fassung zeigt nur, was der Server sendet. Der Root fehlt in der Serverantwort oft. Massgebend ist die Kette, die der Client baut.
- Die PowerShell-Fassung baut die Kette mit dem Windows-Zertifikatsspeicher, also wie ein Windows-Client. Sie zeigt den Root meistens mit. Auf Servern ohne Internetzugang können Zwischenzertifikate fehlen.
- Geprüft wird nur, was der Server unter diesem Namen und Port ausliefert. Weitere Hostnamen, Load Balancer oder CDNs eigens prüfen.
- Widerruf wird nicht geprüft. Es geht nur um den Schlüsseltyp.
- Das ist kein offizielles Werkzeug von Microsoft, Google oder einer CA. Stand der Angaben: 30.12.2026. Die Hersteller können Termine und Umfang ändern.

## Testen

Für die Shell-Fassung erzeugt `test/make_testchain.sh` eine lokale Kette mit P-256 in Root und Zwischen-CA. Unter Git Bash vorher `export MSYS_NO_PATHCONV=1` setzen.

```sh
sh test/make_testchain.sh
./p256check.sh -f test/bad_chain.pem
```

## Lizenz

MIT, siehe `LICENSE`.
