import os
import django

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings.prod")
django.setup()

from apps.accounts.models import User  # noqa: E402


def main() -> None:
    email = os.getenv("SUPERUSER_EMAIL", "").strip().lower()
    password = os.getenv("SUPERUSER_PASSWORD", "")
    if not email or not password:
        print("ensure_superuser: SUPERUSER_EMAIL or SUPERUSER_PASSWORD not set; skipping.")
        return

    username = os.getenv("SUPERUSER_USERNAME", "").strip() or email.split("@")[0]

    existing = User.objects.filter(email__iexact=email).first()
    if existing:
        changed = False
        if not existing.is_superuser:
            existing.is_superuser = True
            changed = True
        if not existing.is_staff:
            existing.is_staff = True
            changed = True
        if existing.role != User.Role.OWNER:
            existing.role = User.Role.OWNER
            changed = True
        if changed:
            existing.save()
            print(f"Promoted existing user to OWNER superuser: {existing.email}")
        else:
            print(f"OWNER superuser already exists: {existing.email}")
        return

    base_username = username
    suffix = 1
    while User.objects.filter(username=username).exists():
        username = f"{base_username}_{suffix}"
        suffix += 1

    user = User.objects.create_superuser(
        username=username,
        email=email,
        password=password,
        role=User.Role.OWNER,
    )
    print(f"Created OWNER superuser: {user.email}")


if __name__ == "__main__":
    main()
