FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    DJANGO_SETTINGS_MODULE=config.settings.prod \
    PORT=8000

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

EXPOSE 8000

# Web service default command.
# For a separate Celery worker service, override with: celery -A config worker -l info
CMD ["sh", "-c", "python manage.py makemigrations accounts customers catalog orders faqs flows inbox ai_engine audit_logs --noinput && python manage.py migrate --noinput && python ensure_superuser.py && python manage.py collectstatic --noinput && daphne -b 0.0.0.0 -p ${PORT:-8000} config.asgi:application"]
