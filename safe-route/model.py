"""Deterministic academic risk model for synthetic urban micro-zones."""
from math import cos, radians
import numpy as np
from sklearn.cluster import KMeans

RADIUS = 6371000
CENTER = (12.9716, 77.5946)
STEP = 0.001
TIER_NAMES = ["high safety", "moderate", "elevated caution", "high risk"]
REPORT_WEIGHTS = {"poor_lighting": 0.20, "deserted": 0.25, "safe_spot": -0.18}


def distance(a, b):
    a, b = np.radians(a), np.radians(b)
    d = b - a
    h = np.sin(d[0] / 2) ** 2 + cos(a[0]) * cos(b[0]) * np.sin(d[1] / 2) ** 2
    return float(2 * RADIUS * np.arcsin(np.sqrt(np.clip(h, 0, 1))))


def sample_path(path, spacing=50):
    if len(path) < 2:
        raise ValueError("A route needs at least two points")
    points = [tuple(path[0])]
    remaining = spacing
    for a, b in zip(path, path[1:]):
        length = distance(a, b)
        if length <= 1e-6:
            continue
        along = remaining
        while along <= length:
            if len(points) >= 20000:
                raise ValueError("Route exceeds prototype sampling limit")
            points.append(tuple(x + (y - x) * along / length for x, y in zip(a, b)))
            along += spacing
        remaining = along - length
    if distance(points[-1], path[-1]) > 1e-6:
        points.append(tuple(path[-1]))
    return points


class RiskModel:
    def __init__(self, reports=()):
        rng = np.random.default_rng(42)
        offsets = (np.arange(50) - 24.5) * STEP
        self.coords = np.array([(CENTER[0] + x, CENTER[1] + y)
                                for x in offsets for y in offsets])
        # Synthetic risk features: lack of lighting, isolation, prior incident proxy.
        base = np.clip((self.coords[:, 0] - CENTER[0]) * 13 + .5, 0, 1)
        features = np.clip(base[:, None] + rng.normal(0, .18, (2500, 3)), 0, 1)
        for report in reports:
            if report.get("category") not in REPORT_WEIGHTS:
                continue
            lat, lng = float(report["lat"]), float(report["lng"])
            idx = self.nearest((lat, lng))
            if distance(self.coords[idx], (lat, lng)) <= 150:
                features[idx] = np.clip(features[idx] + REPORT_WEIGHTS[report["category"]], 0, 1)
        self.model = KMeans(n_clusters=4, random_state=42, n_init=10)
        labels = self.model.fit_predict(features)
        ordered = np.argsort(self.model.cluster_centers_.mean(axis=1))
        ranks = np.empty(4, dtype=int)
        ranks[ordered] = np.arange(4)
        self.tiers = ranks[labels]

    def nearest(self, point):
        delta = self.coords - np.asarray(point)
        delta[:, 1] *= cos(radians(point[0]))
        return int(np.argmin(np.sum(delta**2, axis=1)))

    def score(self, point):
        idx = self.nearest(point)
        covered = distance(self.coords[idx], point) <= 150
        tier = int(self.tiers[idx]) if covered else None
        # Uncovered locations are unknown, not automatically safe.
        return {"risk": tier / 3 if covered else 0.5, "tier": tier,
                "covered": covered}

    def rank(self, candidates, alpha=.35):
        if not candidates or not 0 <= alpha <= 1:
            raise ValueError("Provide candidate routes and alpha in [0,1]")
        maximum = max(float(r["duration_seconds"]) for r in candidates)
        if maximum <= 0:
            raise ValueError("Duration must be positive")
        scored = []
        for route in candidates:
            duration = float(route["duration_seconds"])
            if not 0 < duration <= 86400:
                raise ValueError("Invalid route duration")
            points = sample_path(route["path"])
            scores = [self.score(p) for p in points]
            mean = float(np.mean([s["risk"] for s in scores]))
            scored.append({**route, "mean_risk": mean,
                           "coverage": sum(s["covered"] for s in scores) / len(scores),
                           "cost": alpha * duration / maximum + (1 - alpha) * mean,
                           "waypoints": [{"lat": p[0], "lng": p[1], **s}
                                         for p, s in zip(points, scores)]})
        return {"safest": min(scored, key=lambda r: r["cost"]),
                "fastest": min(scored, key=lambda r: r["duration_seconds"]),
                "routes": scored, "alpha": alpha, "synthetic": True}
