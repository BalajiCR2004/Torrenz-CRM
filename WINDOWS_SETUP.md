# Torrenz Inbox — Windows Local Development & APK Guide

## 1. Start PostgreSQL & Redis (Docker Compose)
```powershell
cd "c:\Torrenz\Whatsapp CRM\torrenz_inbox_backend"
Copy-Item .env.example .env
docker compose up -d
```

## 2. Set Up & Run Django Backend
```powershell
cd "c:\Torrenz\Whatsapp CRM\torrenz_inbox_backend"
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python manage.py makemigrations
python manage.py migrate
python manage.py createsuperuser
```

Start the ASGI server (HTTP + WebSockets) bound to `0.0.0.0:8000` so your Android phone can reach it over Wi-Fi:
```powershell
daphne -b 0.0.0.0 -p 8000 config.asgi:application
```

In a second terminal, start Celery for background AI & WhatsApp jobs:
```powershell
cd "c:\Torrenz\Whatsapp CRM\torrenz_inbox_backend"
.\.venv\Scripts\Activate.ps1
celery -A config worker -l info --pool=solo
```

## 3. Find Your Windows LAN IP
```powershell
ipconfig
```
Look for **IPv4 Address** under your Wi-Fi adapter (e.g., `192.168.1.42`).
Ensure Windows Defender Firewall allows inbound TCP on port `8000`.

## 4. Build the Android APK
### Debug APK (for local LAN testing)
```powershell
cd "c:\Torrenz\Whatsapp CRM\torrenz_inbox_app"
flutter build apk --debug --dart-define=API_BASE_URL=http://192.168.1.42:8000
```
APK output: `torrenz_inbox_app\build\app\outputs\flutter-apk\app-debug.apk`

### Release APK (for Cloud VPS / Production)
```powershell
flutter build apk --release --dart-define=ENV=prod --dart-define=API_BASE_URL=https://api.yourdomain.com
```
APK output: `torrenz_inbox_app\build\app\outputs\flutter-apk\app-release.apk`
