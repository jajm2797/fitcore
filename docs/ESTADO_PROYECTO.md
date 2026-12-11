# Estado del Proyecto — FitCore

_Última actualización: 2026-12-10_

## Stack
| Capa | Tecnología |
|---|---|
| Móvil | Flutter (Feature-First + Clean Architecture) |
| API | Go 1.27, chi, GORM, JWT, Google Sign-In, Gemini (genai) |
| BD | PostgreSQL 17 (dev: docker; prod objetivo: Neon) |
| Infra | Docker Compose (dev), Dockerfile multi-stage (prod), GitHub Actions + Render (planeado) |

## Decisiones vigentes
- IDs: **UUIDv7** en todas las PK. Migraciones SQL versionadas.
- Autenticación: **Google Sign-In + JWT** (sustituye el login email/contraseña descrito originalmente en CU-01 del PDF de arranque).
- Entidades de dominio sin etiquetas GORM; modelos de persistencia separados.
- Documento fuente: `docs/Documentación de Arranque - App Fitness (Flutter + Go + PostgreSQL).pdf`.

## Progreso
| Área | Estado |
|---|---|
| Monorepo, .gitattributes, .gitignore, docker-compose | ✅ Hecho |
| Backend: esqueleto hexagonal + `GET /api/v1/health` (Handler→UseCase→Repository→PostgreSQL) | ✅ Hecho |
| Backend: modelo base GORM con UUIDv7 | ✅ Hecho |
| Migración `000001_create_users_table` + runner golang-migrate (iofs embebido, `cmd/migrate`, auto-run al iniciar la API; `MIGRATE_ON_START=false` lo desactiva) | ✅ Hecho (el resto del esquema pendiente) |
| `UserModel` GORM (+ entidad de dominio `user` sin GORM) | ✅ Hecho |
| Mobile: proyecto Flutter real (`com.fitcore.fitcore_mobile`, Android) + estructura Feature-First restaurada | ✅ Hecho |
| CU-01 … CU-15 (MVP) | ⬜ Pendiente |
| CU-16, CU-17 (Fase 2) | ⬜ Backlog |
| CI/CD (GitHub Actions, golangci-lint) | ⬜ Pendiente |

## Próximos pasos sugeridos
1. CU-01: Google Sign-In + emisión/renovación de JWT.
2. Migraciones del resto del modelo de datos (ver PDF) y CU-02/03/04.

## Verificación Sprint 0 (2026-12-10)
- **Flutter**: `flutter create . --org com.fitcore --project-name fitcore_mobile --platforms android`; `lib/core` y `lib/features/*` restaurados. Dependencias añadidas: flutter_bloc, equatable, dio, get_it, dartz, google_sign_in, flutter_secure_storage, health, flutter_local_notifications, fl_chart, google_fonts. `flutter pub get` OK; `flutter analyze`: **No issues found**.
- **Docker**: `docker compose up -d --build` → `fitcore-db` (postgres:17-alpine) **healthy**, `fitcore-api` (air) up.
- **Health real**: `GET http://localhost:8080/api/v1/health` → **200 OK** `{"status":"ok","database":"up"}` contra PostgreSQL real.
- **Corrección**: el puerto 5432 del host estaba ocupado por otro contenedor (`go-venfintech-postgresdb-1`); el puerto publicado de la BD ahora es `${DB_PORT:-5433}` (en `docker-compose.yml`, `.env.example`). La API sigue usando `db:5432` internamente.
- `go vet` y `go test ./...` OK. Pendiente: commit tras dictamen de auditoría.

## Correcciones de auditoría Sprint 0 (2026-12-10)
1. **Migraciones**: `backend/migrations/000001_create_users_table.{up,down}.sql` (id UUID PK sin DEFAULT, email, full_name, avatar_url, auth_provider con CHECK google/local, google_sub UNIQUE, timestamps, deleted_at + índice). Runner en `internal/infrastructure/persistence/migrator` (golang-migrate + iofs + driver postgres, con advisory lock), `cmd/migrate` y ejecución automática al arrancar la API. Verificado en el contenedor `db`:
```
 Schema |       Name        | Type  |  Owner
 public | schema_migrations | table | fitcore
 public | users             | table | fitcore
```
   `\d users` muestra las 9 columnas, `idx_users_deleted_at`, UNIQUE en email y google_sub y `users_auth_provider_check`; `schema_migrations` = versión 1, dirty=false. Health sigue en 200 tras el arranque con migraciones.
2. **Modelo GORM**: `model.UserModel` (embebe `Base` UUIDv7, `AuthProvider` `default:'google'`, `GoogleSub` `uniqueIndex`, `DeletedAt` indexado). `internal/domain` sin imports ni tags de GORM.
3. **Estructura en Git**: `.gitkeep` en todas las carpetas vacías de `/backend` y `/mobile/lib`.
