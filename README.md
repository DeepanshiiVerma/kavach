# KAVACH

**A Proactive Urban Safety Ecosystem for Late Night Commuters**

B.Tech, 7th Semester | Supervisor: Dr. Shubhra Jain

**Team:** Mula Yuva Hemasri, Snehal Taori, Deepanshi Verma, Kukkudapu Srinidhi, Koyyani Naga Sai Yaagnetha

Kavach is a college project prototype for risk-aware urban navigation and commuter safety. It compares candidate routes, monitors an active journey, provides check-ins and a discreet fake call, and collects community safety observations.

## Project structure

| Directory | Purpose |
| --- | --- |
| `frontend/kavach_app/` | Flutter/Dart mobile client |
| `backend/` | Node.js/Express routing, community reports, SOS and Firebase integration |
| `safe-route/` | Python/NumPy/scikit-learn spatial K-Means model |
| `safety-assistant/` | Guidance knowledge base and Dialogflow/Vertex AI integration notes |
| `docs/` | Architecture, configuration, presentation alignment and evaluation |

## Features

- **Risk-aware routing:** Google Maps candidate routes, 50 m waypoints, four ordered K-Means risk tiers, safest and fastest alternatives.
- **Journey monitoring:** check-in prompt on deviation greater than 350 m or dwell under 15 m for 180 seconds in a high-risk zone.
- **Discreet triggers:** three accelerometer peaks over 2.4 g within 1.2 s opens a simulated incoming call; optional in-app wake-word recognition and check-in escalation.
- **SOS workflow:** 30-second confirmation window, incident record and location updates; user-configured trusted contact delivery (no automatic delivery is assumed).
- **Community reports:** geotagged observations, optional Firestore persistence and scheduled model refresh.
- **Guidance assistant:** configurable Dialogflow/Vertex AI integration with a local informational fallback.

## Local setup

1. Python 3.10+:
   ```sh
   cd safe-route
   python -m venv .venv
   source .venv/bin/activate
   pip install -r requirements.txt
   python server.py
   ```
2. Node.js 20+ (in a second terminal):
   ```sh
   cd backend
   cp .env.example .env
   npm install
   npm start
   ```
3. Flutter (Android/iOS): see [mobile setup](frontend/kavach_app/README.md).
4. Configure your own Google Maps/Firebase project per [configuration](docs/configuration.md). No original project credentials are included.

The API can score explicitly supplied candidate routes without a Google Maps credential, using **synthetic** Bengaluru zones. Google Maps route lookup requires your own key. Firebase, cloud AI and trusted-contact delivery require separately configured services.

## Tests

```sh
cd safe-route && python -m unittest discover -s tests -v
cd ../backend && npm test
```

## Limitations

This is an academic prototype, not an emergency service. Model scores are comparative estimates from synthetic data, not verified street-level safety. A real journey should never depend solely on these scores, sensor detection or notification delivery. Background/locked-screen operation, device permissions, live cloud integration and actual delivery must be validated independently. Presentation benchmark figures are not represented as independently reproduced measurements; see [evaluation notes](docs/evaluation.md).

## License

This project incorporates MIT-licensed third-party code. Copyright and permission notices are retained in [LICENSE](LICENSE).
