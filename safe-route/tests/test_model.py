import unittest
from model import RiskModel, distance, sample_path


class ModelTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.model = RiskModel()

    def test_four_clusters(self):
        self.assertEqual(len(self.model.coords), 2500)
        self.assertEqual(set(self.model.tiers), {0, 1, 2, 3})

    def test_sample_spacing(self):
        points = sample_path([(12.97, 77.59), (12.972, 77.59)])
        self.assertGreater(len(points), 2)
        self.assertTrue(all(distance(a, b) <= 50.01 for a, b in zip(points, points[1:])))

    def test_rank(self):
        routes = [{"id": "a", "duration_seconds": 1200,
                   "path": [[12.9716,77.585],[12.952,77.59],[12.952,77.60],[12.9716,77.605]]},
                  {"id": "b", "duration_seconds": 900,
                   "path": [[12.9716,77.585],[12.99,77.59],[12.99,77.60],[12.9716,77.605]]}]
        result = self.model.rank(routes)
        self.assertEqual(result["fastest"]["id"], "b")
        self.assertEqual(result["safest"]["id"], "a")
        self.assertEqual(result["alpha"], .35)

    def test_unknown(self):
        self.assertFalse(self.model.score((28.6, 77.2))["covered"])

    def test_refresh(self):
        lat, lng = self.model.coords[0]
        reports = [{"lat": lat, "lng": lng, "category": "poor_lighting"}] * 5
        updated = RiskModel(reports)
        self.assertGreaterEqual(updated.score((lat, lng))["risk"], self.model.score((lat, lng))["risk"])


if __name__ == "__main__":
    unittest.main()
