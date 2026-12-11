# FitCore — Directrices para Gemini (Antigravity / Gemini CLI)

Monorepo de una app fitness: `/backend` (Go 1.27 + GORM + PostgreSQL 17), `/mobile` (Flutter), `/docs`.
Antes de empezar cualquier tarea lee `docs/ESTADO_PROYECTO.md` y `docs/CASOS_DE_USO.md`; al terminar, actualiza el estado.

## Backend (Go) — Clean / Hexagonal Architecture

Flujo de dependencias (siempre hacia adentro): `interfaces/http (Handler)` → `application (UseCase)` → `domain (Entities + Ports)` ← `infrastructure (Adapters)`.

```
backend/
  cmd/api/                       # composition root (única zona que conoce todas las capas)
  internal/domain/<feature>/     # entidades puras + interfaces de repositorio (puertos)
  internal/application/<feature>/# casos de uso (orquestación, sin HTTP ni GORM)
  internal/infrastructure/persistence/gorm/{model,repository}/
  internal/interfaces/http/{handler,middleware}/
  migrations/                    # SQL versionado (golang-migrate: NNNNNN_nombre.up|down.sql)
```

Reglas estrictas:
- **Dominio puro**: prohibido importar GORM, chi, `net/http` o cualquier driver. **Prohibido usar etiquetas `gorm:"..."` en entidades de dominio.** Las etiquetas viven solo en `infrastructure/persistence/gorm/model` y se mapean explícitamente a/desde el dominio.
- **UUIDv7 obligatorio** para todas las llaves primarias: `uuid.NewV7()` (nunca `NewRandom`/`gen_random_uuid()` como PK). Los modelos GORM embeben `model.Base`, que lo genera en `BeforeCreate`.
- **Migraciones SQL versionadas** son la única fuente del esquema. Prohibido `AutoMigrate` fuera de tests. Cada migración tiene `.up.sql` y `.down.sql`.
- **SOLID**: inyección de dependencias por constructor contra interfaces; interfaces pequeñas definidas donde se consumen (dominio/aplicación); un caso de uso = una responsabilidad.
- Errores: envolver con `%w`, errores de dominio tipados; los handlers los traducen a códigos HTTP. Logging con `slog`. `context.Context` como primer parámetro.
- DTOs de request/response solo en `interfaces/http`; validación en el borde.
- Tests: unitarios de casos de uso con fakes de los puertos; tests HTTP con `httptest`. `go vet ./...` y `go test ./...` deben pasar antes de cerrar una tarea.
- Auth: **Google Sign-In** (verificación de ID token con `google.golang.org/api/idtoken`) + **JWT** propio (`golang-jwt/jwt/v5`; access 15 min, refresh 7 d, revocable en logout). Gemini vía `google.golang.org/genai` detrás de un puerto (AI Gateway) con salida JSON estructurada.
- Secretos solo por variables de entorno; nunca commitear `.env`.

## Frontend (Flutter) — Feature-First + Clean Architecture

```
mobile/lib/
  core/{config,error,network,theme,router,utils,widgets}
  features/<feature>/{data,domain,presentation}
    data/{datasources,models,repositories}   # implementaciones
    domain/{entities,repositories,usecases}  # Dart puro, sin Flutter ni HTTP
    presentation/{bloc,pages,widgets}
```
Features: `auth`, `anthropometry`, `nutrition`, `hydration`, `workouts`, `wearables`.
- Dependencias: presentation → domain ← data. Repositorios abstractos en domain (DIP).
- Estado con BLoC o Riverpod (elegir uno y mantenerlo). Una feature no importa la capa interna de otra; comparte vía `core` o contratos de dominio.
- Login con Google Sign-In; tokens en almacenamiento seguro; el cliente consume solo la API Go (nunca llama a Gemini directamente).

## Directrices UI/UX Flutter

Al implementar **cualquier** interfaz móvil en `/mobile`, el agente **debe activar y seguir los skills `frontend-design` y `ui-ux-pro-max`**. Tiene libertad creativa para definir una identidad visual moderna de **alto contraste**: **tema oscuro premium estilo fitness-tech**, tipografía con carácter, jerarquía clara, **micro-interacciones** y **animaciones fluidas de última generación** en Flutter (Hero, implicit/explicit animations, Rive/Lottie, haptics), a 60–120 fps. Reglas mínimas: tokens de diseño centralizados en `core/theme` (nada de colores/tamaños hardcodeados en widgets), Material 3, contraste WCAG AA, áreas táctiles ≥ 48 dp, estados vacío/carga/error en cada pantalla y respeto a `reduce motion`.

## Flujo de trabajo

- **100% English Code & Comments:** All source code, identifiers, technical logs, commit messages (Conventional Commits), and Godoc/Dartdoc comments across `/backend` and `/mobile` must be written strictly in English (end-user UI strings remain in Spanish/i18n).
- **Branch-Based Git Workflow:** Starting from Sprint 2, every sprint must be developed on a dedicated feature branch (`feat/sprint-X-...`), pushed to `origin`, and reviewed via Pull Request before merging into `main`.
- Rama principal `main`; commits pequeños y descriptivos (Conventional Commits).
- No introducir dependencias sin justificarlo. No dejar código muerto ni TODOs sin caso de uso asociado.
- Fines de línea LF (`.gitattributes`).
- Desarrollo: `docker compose up --build` levanta `db` (postgres:17-alpine) y `api` (hot-reload con air). Health: `GET /api/v1/health`.

Prefer built-in file reading/editing tools over shell commands, and when running shell commands on Windows, use standard POSIX/Git Bash syntax instead of PowerShell cmdlets.