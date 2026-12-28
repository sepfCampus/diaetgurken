# Privater Ollama-Zugang der Demo-VM

Die Ollama-API des KI-Servers ist nur auf dessen Loopback-Adresse erreichbar. Der
Compose-Dienst `ki-tunnel` stellt eine SSH-Weiterleitung zur Verfügung. Ollama
antwortet bei Anfragen an den Servicenamen mit HTTP 403. Deshalb setzt der
interne Dienst `ki-proxy` den HTTP-Host-Header auf `localhost:11434`. Keiner
der beiden Dienste veröffentlicht einen Port auf der VM. Das Backend erreicht
die API unter `http://ki-proxy:11435`. Der SSH-Schlüssel bleibt unter
`/home/flo/.ssh/diaetgurken_ki` auf der VM und wird nur lesbar eingebunden.

## Voraussetzungen auf der VM

Der Tunnel wurde interaktiv mit `HTTP 200` über
`http://127.0.0.1:11435/api/tags` geprüft. Der Schlüsselzugang zum KI-Server
funktioniert ohne Passwortabfrage. Vor dem Start des Containers prüfen:

```bash
id -u flo
ssh-keygen -F '[77.237.53.194]:24' -f /home/flo/.ssh/known_hosts
stat -c '%u %a %n' /home/flo/.ssh/diaetgurken_ki
```

Die Benutzer-ID von `flo` muss für das aktuelle Tunnel-Image `1000` sein. Der
private Schlüssel muss für andere Benutzer gesperrt sein, zum Beispiel Modus
`600`. Den Schlüssel niemals ins Repository oder in GitLab-Variablen kopieren.

## Einmalige Umstellung

1. Nach dem Push die neue Version von `deploy/server-deploy.sh` auf die VM
   kopieren, mit `bash -n` prüfen und als root-eigenes Skript installieren.
   Der installierte Deploy-Befehl erstellt weiter zuerst ein Datenbank-Backup
   und kopiert danach die neue Compose-Datei, das Tunnel-Dockerfile und die
   Proxy-Konfiguration aus dem CI-Checkout in `/home/flo/diaetgurken-app`.
2. In `/home/flo/diaetgurken-app/.env.demo` zunächst
   `COMPOSE_PROFILES=ki-tunnel` ergänzen. `LLM_PROVIDER=mock` belassen.
3. Den manuellen GitLab-Job `deploy_demo` aus der neuen Pipeline starten.
4. Auf der VM die Verbindung **aus dem Backend-Container** prüfen:

   ```bash
   cd /home/flo/diaetgurken-app
   sudo docker compose --env-file .env.demo -f compose.demo.yml ps ki-tunnel ki-proxy
   sudo docker compose --env-file .env.demo -f compose.demo.yml logs --tail=30 ki-tunnel ki-proxy
   sudo docker compose --env-file .env.demo -f compose.demo.yml exec -T backend \
     node -e "fetch('http://ki-proxy:11435/api/tags').then(r=>{console.log('HTTP '+r.status);process.exit(r.ok?0:1)}).catch(e=>{console.error(e.message);process.exit(1)})"
   ```

5. Erst nach `HTTP 200` die Werte in `.env.demo` setzen:

   ```dotenv
   COMPOSE_PROFILES=ki-tunnel
   LLM_PROVIDER=ollama
   OLLAMA_BASE_URL=http://ki-proxy:11435
   OLLAMA_MODEL=qwen3:4b-instruct-2507-q4_K_M
   OLLAMA_TIMEOUT_MS=120000
   ```

6. Backend und Webdienst mit der neuen Umgebung neu erstellen:

   ```bash
   sudo docker compose --env-file .env.demo -f compose.demo.yml up -d --force-recreate backend web
   curl -fsS http://127.0.0.1:8080/api/health
   ```

   Danach eine Zusammenfassung mit synthetischen Testdaten in der App erzeugen
   und in der Antwort `metadata.provider=ollama` sowie den Modellnamen prüfen.

Der Web-Proxy wartet bis zu 180 Sekunden auf eine API-Antwort; das ist länger
als das standardmäßige Ollama-Limit von 120 Sekunden im Backend. Bei einem
HTTP-504-Fehler zuerst die Backend- und Web-Logs sowie die tatsächliche
Antwortzeit prüfen.

Wenn die Anfrage fehlschlägt, zuerst die Logs von `ki-tunnel` und `ki-proxy`
prüfen. Ein interaktiver Tunnel auf dem VM-Host ist für Docker nicht nötig und
kann mit `Strg+C` beendet werden. Bei einem Neustart der VM startet Docker
beide Dienste erneut.

Falls Docker die Proxy-Konfiguration vor der Datei als Verzeichnis angelegt hat,
sichert das Deploy-Skript dieses Verzeichnis mit dem Suffix `.directory-...`
und installiert die Konfiguration anschließend als Datei. Der Sicherungspfad
steht im Deploy-Log.
