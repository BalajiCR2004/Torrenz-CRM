$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

if (-not (Test-Path ".env")) {
    Copy-Item ".env.example" ".env"
    Write-Host "Created .env from .env.example"
}

Write-Host "Starting PostgreSQL and Redis via Docker Compose..."
docker compose up -d

if (-not (Test-Path ".venv")) {
    Write-Host "Creating Python virtual environment and installing dependencies..."
    python -m venv .venv
    & .\.venv\Scripts\python.exe -m pip install -r requirements.txt
}

Write-Host "Running Django migrations..."
& .\.venv\Scripts\python.exe manage.py makemigrations
& .\.venv\Scripts\python.exe manage.py migrate

Write-Host "Starting Celery worker in background..."
Start-Process -FilePath ".\.venv\Scripts\celery.exe" -ArgumentList "-A config worker -l info --pool=solo" -NoNewWindow

Write-Host "Starting Daphne ASGI server on 0.0.0.0:8000..."
& .\.venv\Scripts\daphne.exe -b 0.0.0.0 -p 8000 config.asgi:application
