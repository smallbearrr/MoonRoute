# MoonRoute infrastructure, no OSRM source.

import unittest

from tool import compare_pair


class RouteComparisonTests(unittest.TestCase):
    def compare_routes(self, **changes):
        route = {
            "weight": 1000.0,
            "duration": 1000.0,
            "distance": 10332.6,
            "geometry": "reference geometry",
        }
        query = {"id": "route-000001", "service": "route"}
        reference = {"status": 200, "body": {"code": "Ok", "routes": [route]}}
        candidate = {
            "status": 200,
            "body": {"code": "Ok", "routes": [{**route, **changes}]},
        }
        tolerance = {"absolute": 0.1, "relative": 1e-6, "coordinate": 1e-6}
        return compare_pair(query, reference, candidate, tolerance)

    def test_distance_at_absolute_tolerance_is_consistent(self):
        result = self.compare_routes(distance=10332.7)

        self.assertEqual(result["category"], "consistent")
        self.assertEqual(result["differences"], [])

    def test_route_with_equal_weight_and_different_geometry_is_equivalent(self):
        for field, value in (("distance", 10333.0), ("duration", 1001.0)):
            with self.subTest(field=field):
                result = self.compare_routes(geometry="candidate geometry", **{field: value})

                self.assertEqual(result["category"], "equivalent")
                self.assertTrue(any(item.startswith(f"{field}:") for item in result["differences"]))
                self.assertIn("route geometry or road details differ", result["differences"])

    def test_route_with_equal_weight_and_different_duration_is_equivalent(self):
        result = self.compare_routes(duration=1001.0)

        self.assertEqual(result["category"], "equivalent")

    def test_route_with_weight_outside_tolerance_is_inconsistent(self):
        result = self.compare_routes(weight=1000.2, geometry="candidate geometry")

        self.assertEqual(result["category"], "inconsistent")
        self.assertTrue(any(item.startswith("weight:") for item in result["differences"]))
