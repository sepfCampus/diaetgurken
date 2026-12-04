# Build und Deploy auf der Ubuntu-VM

Die Jobs `backend_build`, `frontend_build`, `vm_smoke` und `deploy_demo` verwenden
den Projekt-Runner mit dem Tag `linux-deploy`. Der Windows-Runner wird von dieser
Pipeline nicht mehr benötigt. `deploy_demo` bleibt ein manueller Job.

## Einmalige Einrichtung auf der VM

Der Shell-Runner benötigt Node.js/npm und Flutter auf dem **Host**. Die
Backend-Docker-Installation stellt diese Werkzeuge nicht für den Runner bereit.
Das Setup installiert Ubuntu-Pakete und Flutter 3.41.4 im Home des Benutzers
`gitlab-runner`. Das Flutter-Archiv wird mit dem SHA-256-Wert aus dem offiziellen
Flutter-Release-Index geprüft. Es verändert weder Docker-Berechtigungen noch
GitLab-Runner-Tokens oder die laufenden App-Container.

1. Das Setup-Skript **vor dem Push der CI-Änderung** von PowerShell aus auf die
   VM kopieren (im Repository-Verzeichnis ausführen):

   ```powershell
   scp .\deploy\setup-linux-runner-build.sh flo@10.11.24.136:/tmp/setup-linux-runner-build.sh
   ```

2. Per SSH anmelden, Skript prüfen und ausführen:

   ```bash
   bash -n /tmp/setup-linux-runner-build.sh
   sudo bash /tmp/setup-linux-runner-build.sh
   ```

3. Werkzeuge als Runner-Benutzer kontrollieren:

   ```bash
   sudo -u gitlab-runner -H node --version
   sudo -u gitlab-runner -H npm --version
   sudo -u gitlab-runner -H /home/gitlab-runner/flutter/bin/flutter --version
   df -h /
   ```

   Die ersten Flutter-Aufrufe laden zusätzliche SDK-Artefakte. Deshalb sind
   Internetzugang und mehrere GB freier Speicherplatz auf der VM nötig.

   Wenn ein unterbrochener Installationsversuch ein unvollständiges Flutter-
   Verzeichnis hinterlassen hat, dieses zuerst auf der VM beiseitelegen:

   ```bash
   sudo mv /home/gitlab-runner/flutter \
     "/home/gitlab-runner/flutter.incomplete-$(date +%Y%m%d-%H%M%S)"
   sudo bash /tmp/setup-linux-runner-build.sh
   ```

   Das Setup entpackt neue Installationen zunächst in ein temporäres Verzeichnis
   und verschiebt sie erst nach erfolgreicher Prüfung an den endgültigen Ort.

## Umstellung und Prüfung

Nach erfolgreichem Setup die geänderte `.gitlab-ci.yml` zusammen mit dem
Setup-Skript und dieser Anleitung committen und pushen. Die neue
Pipeline baut Backend und Flutter-Web-Frontend auf der VM. Das Frontend wird
als GitLab-Artefakt gespeichert und vom manuellen `deploy_demo`-Job geladen.
Dieser verwendet weiter den fest installierten Deploy-Befehl, erstellt ein
PostgreSQL-Backup und prüft danach `/api/health`.

Erst wenn `backend_build`, `frontend_build` und `deploy_demo` in einer **neuen**
Pipeline erfolgreich waren und die App über den SSH-Tunnel funktioniert, kann
der Windows-Runner im GitLab-Projekt pausiert oder entfernt werden.

Die VM hat 4 CPUs und 8 GB RAM. Falls beide Build-Jobs gleichzeitig zu viel
Speicher benötigen, die Runner-Parallelität in `/etc/gitlab-runner/config.toml`
auf `concurrent = 1` setzen und den Runner-Dienst neu starten.
