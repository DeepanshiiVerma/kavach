# Kavach mobile client

Flutter source for the Kavach Android and iOS mobile prototype.

## Run locally

Install Flutter and the platform SDKs. From this directory, generate local platform scaffolding (the tracked Dart source is preserved):

```sh
python3 setup_mobile.py
flutter pub get
flutter test
```

The setup script configures Android location, internet and microphone permissions and iOS usage descriptions. Set KAVACH_ANDROID_MAPS_KEY and KAVACH_IOS_MAPS_KEY in your environment before setup if using the map widget. Generated platform wrappers are local and ignored to avoid committing restricted API keys. Verify deployment targets and permission settings against your installed plugin versions. Avoid using cleartext HTTP outside local development.

Start the backend and model first. For Android connected by USB or emulator, use `adb reverse tcp:8080 tcp:8080`; iOS simulator can use loopback. Then run:

```sh
flutter run --dart-define=API_URL=http://127.0.0.1:8080
```

Tap **Score synthetic route examples** to test route comparison without a Maps key. To display the Google Maps widget, add your restricted Maps keys in native Android/iOS configuration and use `--dart-define=MAPS_ENABLED=true`. Real route lookup requires the backend Directions key.

For Firebase auth, create your own iOS and Android Firebase apps (matching generated application IDs) and supply the platform's app ID, project ID, messaging sender ID and API key as `--dart-define` values: `FIREBASE_ENABLED=true`, `FIREBASE_APP_ID`, `FIREBASE_PROJECT_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_API_KEY`. Enable email/password sign-in. Use an HTTPS backend configured for the same project for physical devices. Do not commit local service configuration or private credentials.

The app records foreground GPS while monitoring, prompts for a response after anomaly detection, and uses a user-entered trusted contact for the SOS outbox. The wake-word listener is an explicitly enabled speech session, not continuous locked-screen detection. The mock incoming call requires an active monitoring session for shake detection and does not place a real call. Device availability, voice duration, GPS reliability, notification delivery and true background behavior must be validated on actual hardware.
