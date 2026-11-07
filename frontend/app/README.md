# Flutter-App

Die API-Adresse wird beim Build über `API_BASE_URL` festgelegt. Ohne Angabe
verwendet die App weiterhin `http://localhost:3000/api` für die lokale
Entwicklung.

```powershell
cd frontend/app
flutter build web --dart-define=API_BASE_URL=https://demo.example.org/api
```

`demo.example.org` ist nur ein Beispiel und muss durch die spätere Demo-Domain
ersetzt werden. Der Wert wird in die Web-App eingebaut. Für eine andere
API-Adresse muss die App erneut gebaut werden. Die Demo-Domain wird festgelegt,
sobald die Hosting-Umgebung bekannt ist.
