#!/bin/sh
# p256check.sh: zeigt pro Zertifikat der Serverkette den Schluesseltyp.
# Aufruf:  ./p256check.sh host [port]      oder    ./p256check.sh -f kette.pem
# Betroffen ab 15.3.2027 (Chrome, Edge) bzw. 23.2.2027 (Windows, nur Roots):
# ein CA-Zertifikat der Kette mit ECDSA P-256 (prime256v1).
set -e
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
if [ "$1" = "-f" ]; then
  cp "$2" "$T/all.pem"
else
  H=$1; P=${2:-443}
  openssl s_client -connect "$H:$P" -servername "$H" -showcerts </dev/null 2>/dev/null > "$T/all.pem"
fi
cd "$T"
awk '/BEGIN CERT/{n++} n{print > ("c" n ".pem")} /END CERT/{}' all.pem
ls c*.pem >/dev/null 2>&1 || { echo "Keine Zertifikate empfangen. Host, Port und Datei pruefen."; exit 1; }
bad=0
printf '%-26s %-7s %-10s %s\n' ZERTIFIKAT ROLLE SCHLUESSEL URTEIL
for f in c*.pem; do
  cn=$(openssl x509 -in "$f" -noout -subject -nameopt multiline | sed -n 's/^ *commonName *= //p')
  [ -n "$cn" ] || cn=$(openssl x509 -in "$f" -noout -subject -nameopt multiline | sed -n 's/^ *organizationName *= //p')
  if openssl x509 -in "$f" -noout -ext basicConstraints 2>/dev/null | grep -q 'CA:TRUE'; then role=CA; else role=Server; fi
  key=$(openssl x509 -in "$f" -noout -text | sed -n 's/.*ASN1 OID: //p;s/.*Public-Key: (\([0-9]*\) bit)/RSA-\1/p' | head -1)
  case "$key" in prime256v1) key=P-256 ;; secp384r1) key=P-384 ;; secp521r1) key=P-521 ;; esac
  if [ "$role" = CA ] && [ "$key" = P-256 ]; then v="BETROFFEN"; bad=1; else v=ok; fi
  printf '%-26s %-7s %-10s %s\n' "$(echo "$cn" | cut -c1-26)" "$role" "$key" "$v"
done
echo
if [ $bad -eq 1 ]; then echo "Ergebnis: CA mit P-256 in der Kette. Ersatzkette bei der CA anfragen."; else echo "Ergebnis: kein P-256 in den gesendeten CA-Zertifikaten."; fi
echo "Hinweis: der Root fehlt in der Serverantwort oft. Massgebend ist die Kette, die der Client baut."
