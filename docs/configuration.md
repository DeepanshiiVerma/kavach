# Configuration

## Google Maps

Enable Directions API and the mobile Maps SDKs in a new Google Cloud project. Put the server-only Directions key in `backend/.env`; restrict mobile keys to the application identifiers and install them in native platform configuration. Never commit keys. Synthetic route fixtures can be scored without any Maps key.

## Firebase

Create a Firebase project and enable Authentication (email/password) and Cloud Firestore. Use FlutterFire CLI to generate local options; they are ignored by Git. The app can also run in local demonstration mode. On the server set `FIREBASE_ENABLED=true`, `FIREBASE_PROJECT_ID` and configure Application Default Credentials using a dedicated service identity (or local application-default login). The server verifies ID tokens for authenticated events. Without Firebase, API event data is stored only in memory for local evaluation.

To approve a community observation, review the report and set its approved field to true in the Firebase console. Never publish identifiable personal details. Create Firestore collections `communityReports`, `sosEvents` and `sosOutbox`. Keep client direct access disabled unless separately designed and audited; the server uses the admin SDK. The backend only exposes reports as anonymized category/geolocation records. Deploy only behind HTTPS, and establish a retention/deletion policy before handling actual users.

## SOS delivery

A phone number entered by the user is a trusted contact. Backend escalation creates an outbox entry with the incident and contact. To send automatically, set `SOS_WEBHOOK_URL` and `SOS_WEBHOOK_TOKEN` to a trusted delivery provider you operate; review provider requirements and consent before enabling. The endpoint must support idempotency using the Idempotency-Key header and handle sos, location_update and closed event types. An initially accepted incident also sends subsequent foreground location updates to the configured provider. The application shows delivery status rather than promising a message was sent. Live location is recorded while the foreground journey is active. The location share button opens the device's SMS composer as a manual fallback.

## Guidance assistant

The local guidance knowledge base is used by default. Optional Google AI configuration is described in `safety-assistant/README.md`. No API credentials or original hosted endpoints are included.

## Deployment and refresh

Run the model and backend as separate services on a Compute Engine VM or locally, bind the model to localhost, use an HTTPS reverse proxy for the API and protect any service credentials. Schedule `node src/refresh.js` from `backend/` once per night (for example via cron). It reads approved Firestore reports and calls the private model refresh endpoint. The refresh key must match on both services. Use a scheduler with retry/monitoring in production.
