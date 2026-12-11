# System architecture

```mermaid
flowchart TD
 M[Flutter mobile: GPS, microphone, accelerometer] --> E[Express API]
 E --> G[Google Maps Directions]
 E --> P[Python K-Means risk service]
 E --> F[Firebase Auth / Firestore]
 E --> A[Dialogflow / Vertex AI guidance]
 E --> S[Configured trusted-contact outbox]
 F --> N[Nightly refresh job]
 N --> P
```

Tier 1: Flutter/Dart, location and motion sensors, Google Maps SDK.

Tier 2: Express validates route requests, calls Google Directions, orchestrates spatial risk scoring, and records SOS/location events and community observations.

Tier 3: Python, NumPy and scikit-learn. Candidate route polylines are sampled every 50 m. Four K-Means clusters are ordered by risk-feature centroids. Rank by J(p) = alpha × normalized travel time + (1 − alpha) × mean risk; alpha defaults to 0.35. Fastest route is ranked independently.

Tier 4: Firebase Authentication and Cloud Firestore. Application Default Credentials are loaded only when configured. The backend and Python service can be deployed to Google Compute Engine. No deployment is assumed.

Risk tiers: high safety (lowest estimated risk), moderate, elevated caution, high risk. The coverage flag distinguishes waypoints outside the synthetic model grid.

Safety thresholds: >350 m route deviation; <15 m displacement over 180 s in a high-risk zone; 3 motion peaks >2.4g in 1.2 s; 30 s response window. Wake word/check-in expiry can start escalation. These are prototype rules, not validated device guarantees.
