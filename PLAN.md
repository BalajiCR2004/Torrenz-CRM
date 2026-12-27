# Torrenz Inbox — Architecture & Implementation Plan

## 1. Final Recommended Technology Stack

| Layer | Technology | Purpose & Notes |
| :--- | :--- | :--- |
| **Mobile App** | **Flutter & Dart** | Native-compiled Android APK with Material 3 UI. |
| **State Management** | **Riverpod** (`flutter_riverpod`) | Compile-safe, testable state & dependency injection. |
| **Navigation** | **GoRouter** | Declarative routing, deep-linking, and auth guards. |
| **Networking** | **Dio** + `web_socket_channel` | REST APIs with JWT interceptors + real-time Django Channels WebSockets. |
| **Local Storage** | `flutter_secure_storage` | Encrypted storage for JWT access/refresh tokens. |
| **Backend** | **Django + DRF (Python)** | Modular apps, Django REST Framework, JWT (`simplejwt`), and Django Channels. |
| **Database** | **PostgreSQL + Django ORM** | Relational integrity for orders, products, customers, and logs. |
| **Queues & Cache** | **Redis + Celery** | Reliable async message processing, AI retries, and Channels layer. |
| **AI Engine** | **OpenAI API** | Grounded responses, language detection (EN/TA/Tanglish/HI), recommendations. |
| **Messaging** | **WhatsApp Cloud API** | Official Meta webhooks + local **Simulator Mode** for offline/dev testing. |
| **Local Infra** | **Docker Compose** | Runs PostgreSQL and Redis locally on Windows. |

---

## 2. Architecture Diagram

```mermaid
flowchart LR
    subgraph Android["Android Phone (Torrenz Inbox APK)"]
        UI["Material 3 UI (15 Screens)"]
        State["Riverpod + GoRouter"]
        Net["Dio (REST) + WebSocket"]
        UI --> State --> Net
    end

    subgraph Windows["Local Windows / Cloud VPS (Django + Daphne/Uvicorn)"]
        API["DRF Views + JWT & Role Permissions"]
        WS["Django Channels (WebSockets)"]
        Queue["Celery Workers (AI & WA)"]
        AI["AI Engine (Grounded + Lang Detect)"]
        WA["WhatsApp Service (Cloud / Simulator)"]
        API --> Queue
        Queue --> AI
        Queue --> WA
        Queue --> WS
    end

    subgraph Infra["Docker Compose / Managed DB"]
        PG[("PostgreSQL (Django ORM)")]
        RD[("Redis (Broker & Channels)")]
    end

    subgraph External["External APIs"]
        OAI["OpenAI API"]
        Meta["WhatsApp Cloud API"]
    end

    Net <-->|"LAN IP / HTTPS + WSS"| API
    Net <-->|"Real-time Events"| WS
    API <--> PG
    Queue <--> RD
    AI <--> OAI
    WA <-->|"Prod Only"| Meta
```

---

## 3. Flutter Folder Structure (Clean Architecture)

```text
torrenz_inbox_app/
├── lib/
│   ├── main.dart
│   ├── app.dart
│   ├── core/
│   │   ├── config/          # Env config (DEV_LAN_URL / PROD_URL via --dart-define)
│   │   ├── network/         # Dio client, auth interceptor, Socket.IO service
│   │   ├── router/          # GoRouter setup, bottom nav shell, drawer, auth guards
│   │   ├── storage/         # Secure token storage
│   │   ├── theme/           # Material 3 theme, colors, typography
│   │   └── widgets/         # Shared loading, error, empty-state widgets
│   └── features/
│       ├── auth/            # Login, session persistence
│       ├── dashboard/       # Overview KPIs & quick actions
│       ├── inbox/           # Conversation list, chat screen, customer info panel
│       ├── customers/       # Customer list & details
│       ├── products/        # Products, stock, specs, warranty
│       ├── categories/      # Category management
│       ├── orders/          # Orders & sales management
│       ├── faqs/            # Admin-managed FAQs
│       ├── ai_config/       # AI prompts, provider settings
│       ├── ai_playground/   # Test AI responses locally
│       ├── analytics/       # Charts & AI usage metrics
│       ├── staff/           # Owner/Admin/Staff management
│       ├── whatsapp/        # Integration status & simulator trigger
│       ├── monitoring/      # System & queue health
│       ├── audit_logs/      # Activity & security logs
│       └── settings/        # App preferences & server URL info
└── pubspec.yaml
```

*Each feature folder follows:* `data/` (models, datasources, repo impl) → `domain/` (entities, repo interfaces, usecases) → `presentation/` (providers, screens, widgets).

---

## 4. Backend Folder Structure (Modular Django)

```text
torrenz_inbox_backend/
├── config/
│   ├── settings/
│   │   ├── base.py          # Shared settings, installed apps, DRF, Channels, Celery
│   │   ├── dev.py           # Local Windows dev (DEBUG=True, ALLOWED_HOSTS=['*'])
│   │   └── prod.py          # Cloud VPS production settings (HTTPS, strict hosts)
│   ├── urls.py              # Root API routing
│   ├── asgi.py              # ASGI entry point (HTTP + WebSockets)
│   └── celery.py            # Celery app configuration
├── apps/
│   ├── accounts/            # Custom User (OWNER/ADMIN/STAFF), JWT auth, permissions
│   ├── customers/           # Customer profiles & history
│   ├── catalog/             # Categories & Products (specs, price, stock, warranty)
│   ├── orders/              # Orders & OrderItems management
│   ├── faqs/                # Admin-managed FAQs for AI grounding
│   ├── inbox/               # Conversations, Messages, WebSocket consumers, claiming
│   ├── ai_engine/           # OpenAI integration, language detection, grounding, playground
│   ├── whatsapp/            # Cloud API webhooks + Simulator endpoints
│   ├── analytics/           # Usage & sales aggregations
│   ├── audit_logs/          # Action logging middleware/signals
│   └── monitoring/          # Health checks (DB, Redis, Celery, WhatsApp)
├── manage.py
├── requirements.txt
├── docker-compose.yml       # PostgreSQL + Redis
└── .env.example
```

---

## 5. Database Schema (PostgreSQL + Django ORM)

Core models and relationships:
- **`User`**: `id`, `name`, `email`, `passwordHash`, `role` (`OWNER | ADMIN | STAFF`), `isActive`, `createdAt`
- **`Customer`**: `id`, `phone` (unique), `name`, `preferredLanguage` (`EN | TA | TANGLISH | HI`), `notes`, `createdAt`
- **`Category`**: `id`, `name`, `description`
- **`Product`**: `id`, `categoryId` → `Category`, `name`, `sku`, `description`, `specs` (JSON), `price`, `stock`, `warrantyMonths`, `isActive`
- **`Order` & `OrderItem`**:
  - `Order`: `id`, `customerId` → `Customer`, `assignedToId` → `User`, `status` (`PENDING | CONFIRMED | SHIPPED | DELIVERED | CANCELLED`), `totalAmount`, `createdAt`
  - `OrderItem`: `id`, `orderId` → `Order`, `productId` → `Product`, `quantity`, `unitPrice`
- **`Conversation`**: `id`, `customerId` → `Customer`, `assignedToId` → `User?`, `mode` (`AI | HUMAN`), `status` (`OPEN | RESOLVED`), `lastMessageAt`
- **`Message`**: `id`, `conversationId` → `Conversation`, `senderType` (`CUSTOMER | AI | STAFF`), `senderId` (nullable), `content`, `detectedLang`, `waMessageId`, `status` (`QUEUED | SENT | DELIVERED | FAILED`), `createdAt`
- **`Faq`**: `id`, `question`, `answer`, `language`, `isActive`
- **`AiConfig`**: `id`, `provider`, `model`, `systemPrompt`, `temperature`, `isEnabled`
- **`AuditLog`**: `id`, `userId` → `User?`, `action`, `entity`, `entityId`, `metadata` (JSON), `createdAt`

---

## 6. Local Development Workflow (Windows + Android Phone)

1. **Infrastructure**: Run `docker compose up -d` in `torrenz_inbox_backend` to start PostgreSQL (`5432`) and Redis (`6379`).
2. **Backend**: Activate Python venv, run `python manage.py migrate`, and start the ASGI server (`daphne -b 0.0.0.0 -p 8000 config.asgi:application`) + Celery worker (`celery -A config worker -l info`). Binding `0.0.0.0:8000` makes it reachable over Wi-Fi.
3. **Find Windows LAN IP**: Run `ipconfig` in PowerShell and note the IPv4 address (e.g., `192.168.1.42`). Ensure Windows Firewall allows inbound TCP on port `8000`.
4. **Connect Android Phone**: Phone and PC must be on the same Wi-Fi. Pass the LAN IP at build/run time using `--dart-define=API_BASE_URL=http://192.168.1.42:8000` (never hardcoded `localhost`).
5. **Simulated WhatsApp**: Use the app's **WhatsApp Integration** screen (or a REST endpoint) to inject simulated incoming customer messages, triggering Celery → AI Engine → Django Channels WebSocket → Android Inbox in real time.

---

## 7. APK Generation Strategy

- **Environment Separation**: `core/config/app_config.dart` reads `String.fromEnvironment('API_BASE_URL')` and `String.fromEnvironment('ENV', defaultValue: 'dev')`.
- **Local Testing APK**:
  ```powershell
  flutter build apk --debug --dart-define=API_BASE_URL=http://<YOUR_LAN_IP>:8000
  ```
- **Production Release APK** (after cloud VPS + HTTPS setup):
  ```powershell
  flutter build apk --release --dart-define=ENV=prod --dart-define=API_BASE_URL=https://api.yourdomain.com
  ```
- **Cloud Readiness**: Switching from local Windows to a cloud VPS requires **zero code changes**—only updating `.env` on the server and passing the new HTTPS URL via `--dart-define` when building the release APK.

---

## 8. Phased Roadmap

1. **Phase 1**: Architecture, stack, folder structure, DB schema.
2. **Phase 2**: Docker Compose (Postgres + Redis), Django + DRF + Channels + Celery setup, Flutter project scaffold.
3. **Phase 3**: Auth, RBAC (Owner/Admin/Staff), Mobile Dashboard & Navigation Shell.
4. **Phase 4**: Customer, Category, Product & FAQ Management.
5. **Phase 5**: Simulated WhatsApp Inbox & Real-time WebSockets.
6. **Phase 6**: AI Engine (OpenAI, grounding, language detection, recommendations).
7. **Phase 7**: Human takeover, staff claiming & Order management.
8. **Phase 8**: Analytics, AI Config, Playground, Audit Logs & System Monitoring.
9. **Phase 9**: Real WhatsApp Cloud API integration.
10. **Phase 10**: Testing, Debug/Release APK builds & deployment guide.
