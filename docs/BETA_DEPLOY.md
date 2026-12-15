# FitCore Free-Tier Beta Deployment Guide (Render + Neon + Android Release APK)

This guide describes how to deploy FitCore's Go API and PostgreSQL database on a **$0/month no-credit-card** stack using **Neon Free Serverless Postgres** and **Render Free Web Service**, and how to build a personally signed Android `release` APK.

> **Security rule:** `GEMINI_API_KEY`, `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, and `DATABASE_URL` live **only** on Render. Never embed them in the Flutter client or commit `key.properties` / `.jks` keystores.

---

## 1. Provision PostgreSQL on Neon (Free Tier)

1. Sign up at [neon.tech](https://neon.tech) (no credit card required) and create a new project (PostgreSQL 17, closest region to your Render service, e.g., `us-east-2`).
2. Copy the **Connection String** with `sslmode=require`.
   - **Recommended:** Use Neon's **direct** endpoint (without `-pooler`) for `DATABASE_URL` — FitCore's Go pool is capped at `MaxOpenConns=10`, which is well within Neon's connection limit and avoids PgBouncer transaction-pooling contention with `golang-migrate`'s `pg_advisory_lock`.
   - If you prefer using a `-pooler` endpoint for runtime traffic (`DATABASE_URL`), also set `DIRECT_DATABASE_URL` to the non-pooled Neon endpoint so startup migrations acquire `pg_advisory_lock` directly:
     ```text
     postgres://<user>:<password>@<endpoint>.<region>.aws.neon.tech/<db>?sslmode=require
     ```
3. FitCore's API automatically configures a conservative connection pool (`MaxOpenConns=10`, `MaxIdleConns=2`, `ConnMaxLifetime=5m`, `ConnMaxIdleTime=2m`) so Neon compute can cleanly scale to zero after 5 minutes of inactivity.

---

## 2. Deploy the Go API on Render (Free Web Service)

1. Sign up at [render.com](https://render.com) and connect your GitHub repository.
2. Create a new **Blueprint** pointing to `render.yaml` at the repository root.
   - `render.yaml` provisions **only** a `web` service (`plan: free`, `runtime: docker`, `dockerfilePath: ./backend/Dockerfile`, `healthCheckPath: /api/v1/health`).
   - Do **not** provision a Render Postgres instance (Render Free Postgres expires after 30 days; Neon Free does not).
3. In the Render Dashboard, fill in the `sync: false` environment variables:
   - `DATABASE_URL`: your Neon connection string (`?sslmode=require`).
   - `JWT_ACCESS_SECRET`: a cryptographically random 32+ byte secret.
   - `JWT_REFRESH_SECRET`: a distinct cryptographically random 32+ byte secret.
   - `GOOGLE_SERVER_CLIENT_ID`: your Google Cloud OAuth 2.0 **Web** Client ID.
   - `GEMINI_API_KEY`: your Google AI Studio Gemini API key.
4. `AUTO_MIGRATE_ON_STARTUP=true` is pre-configured in `render.yaml`, so migrations `000001` through `000012` run automatically before the HTTP listener binds to `0.0.0.0:$PORT`.
5. Verify health after deploy:
   ```bash
   curl -i https://<your-service>.onrender.com/api/v1/health
   ```
   > **Cold start note:** Render Free Web Services spin down after 15 minutes of inactivity. The first request after idle takes ~45–60 seconds while the container wakes up and Neon resumes compute.

---

## 3. Generate a Personal Android Release Keystore

1. Generate an upload keystore (stored outside Git; `*.jks`, `*.keystore`, and `key.properties` are gitignored):
   ```bash
   keytool -genkey -v -keystore mobile/android/app/fitcore-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias fitcore
   ```
2. Create `mobile/android/key.properties`:
   ```properties
   storePassword=<your-store-password>
   keyPassword=<your-key-password>
   keyAlias=fitcore
   storeFile=fitcore-release.jks
   ```
3. Extract the `SHA-1` fingerprint of your release certificate:
   ```bash
   keytool -list -v -keystore mobile/android/app/fitcore-release.jks -alias fitcore | grep SHA1
   ```
4. In **Google Cloud Console → APIs & Services → Credentials**:
   - Register the release `SHA-1` (with package name `com.fitcore.fitcore_mobile`) in your **Android** OAuth 2.0 Client ID.
   - Keep your **Web** OAuth 2.0 Client ID configured as `GOOGLE_SERVER_CLIENT_ID` on both Render and the Flutter `--dart-define`.

---

## 4. Build the Signed arm64 Release APK

Run from `mobile/`:

```bash
flutter build apk --release --target-platform android-arm64 \
  --dart-define=API_BASE_URL=https://<your-service>.onrender.com/api/v1 \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<your-web-client-id>
```

- Release builds enforce HTTPS (`usesCleartextTraffic` is isolated to `src/debug/AndroidManifest.xml`).
- Read-only Android Health Connect permissions (`READ_STEPS`, `READ_HEART_RATE`, `READ_ACTIVE_CALORIES_BURNED`, `READ_SLEEP`) are preserved in `src/main/AndroidManifest.xml`.
- Output APK: `mobile/build/app/outputs/flutter-apk/app-release.apk`.
