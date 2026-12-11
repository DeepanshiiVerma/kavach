# Spatial risk model

The K-Means service uses four ordered risk tiers and a deterministic synthetic 50 × 50 Bengaluru grid for reproducibility. This is not measured crime data.

Run `python server.py` on port 5001; POST `/rank` with `routes` containing an ID, duration_seconds and path (latitude/longitude pairs), and optional alpha. POST `/refresh` with approved reports and the configured model refresh bearer token. The service is bound to loopback and is intended to be called by the backend.
