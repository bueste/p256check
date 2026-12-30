#!/bin/sh
# Erzeugt eine lokale Testkette mit P-256 in Root und Zwischen-CA: test/bad_chain.pem
# Nur zum Testen. Die Zertifikate sind nirgends vertrauenswuerdig.
# Git Bash unter Windows: vorher  export MSYS_NO_PATHCONV=1
set -e
cd "$(dirname "$0")"
openssl ecparam -name prime256v1 -genkey -noout -out root.key
openssl req -x509 -new -key root.key -sha256 -days 30 -subj "/CN=Test Root CA P-256" \
  -addext "basicConstraints=critical,CA:TRUE" -out root.pem
openssl ecparam -name prime256v1 -genkey -noout -out int.key
openssl req -new -key int.key -subj "/CN=Test Issuing CA P-256" -out int.csr
printf 'basicConstraints=critical,CA:TRUE,pathlen:0\n' > int.ext
openssl x509 -req -in int.csr -CA root.pem -CAkey root.key -CAcreateserial -days 30 -sha256 -extfile int.ext -out int.pem
openssl ecparam -name prime256v1 -genkey -noout -out srv.key
openssl req -new -key srv.key -subj "/CN=www.beispiel.test" -out srv.csr
printf 'basicConstraints=CA:FALSE\n' > srv.ext
openssl x509 -req -in srv.csr -CA int.pem -CAkey int.key -CAcreateserial -days 30 -sha256 -extfile srv.ext -out srv.pem
cat srv.pem int.pem root.pem > bad_chain.pem
echo "Fertig: test/bad_chain.pem"
