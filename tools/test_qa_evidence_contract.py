import unittest
from pathlib import Path

from qa_evidence_contract import normalize_report, validate_manifest


class QAEvidenceContractTests(unittest.TestCase):
    def setUp(self):
        self.path = Path("source.json")

    def test_single_boss_win_is_not_campaign_completion(self):
        report = {
            "finish_reason": "boss_defeated", "class": "warrior", "map": "emberforge",
            "player_dead": False, "boss_type": "anvilward", "boss_hp": 0, "boss_max_hp": 100,
        }
        result = normalize_report("offline_session", report, self.path, run_id="123", commit_sha="abc")
        self.assertEqual(result["outcome"]["status"], "passed")
        self.assertEqual(result["outcome"]["campaign_completion"], "not_tested")
        self.assertEqual(result["coverage"]["bosses_defeated"], ["anvilward"])
        self.assertEqual(result["run"]["commit_sha"], "abc")

    def test_player_death_fails_offline_combat(self):
        report = {"finish_reason": "player_dead", "class": "warrior", "map": "frostvale", "player_dead": True}
        result = normalize_report("offline_session", report, self.path)
        self.assertEqual(result["outcome"]["status"], "failed")
        self.assertTrue(result["outcome"]["player_dead"])

    def test_timeout_is_incomplete_not_a_win(self):
        report = {"finish_reason": "time_limit", "class": "warrior", "map": "dungeon", "player_dead": False, "boss_type": "boss"}
        result = normalize_report("offline_session", report, self.path)
        self.assertEqual(result["outcome"]["status"], "incomplete")
        self.assertFalse(result["outcome"]["boss_defeated"])

    def test_full_story_boss_matrix_requires_all_declared_bosses(self):
        report = {
            "class": "warrior", "bosses_tested": 2, "bosses_defeated": 2, "all_defeated": True,
            "results": [
                {"boss": "boss", "map": "dungeon", "boss_defeated": True, "finish_reason": "boss_defeated", "player_dead": False},
                {"boss": "glaciertitan", "map": "frostvale", "boss_defeated": True, "finish_reason": "boss_defeated", "player_dead": False},
            ],
            "limitations": ["Warrior only"],
        }
        result = normalize_report("offline_story_scout", report, self.path)
        self.assertEqual(result["outcome"]["status"], "passed")
        self.assertEqual(result["coverage"]["bosses_defeated"], ["boss", "glaciertitan"])
        self.assertEqual(result["outcome"]["campaign_completion"], "not_tested")

    def test_failed_boss_in_scout_is_not_hidden_by_other_wins(self):
        report = {
            "class": "warrior", "bosses_tested": 2, "bosses_defeated": 1, "all_defeated": False,
            "results": [
                {"boss": "boss", "map": "dungeon", "boss_defeated": True, "finish_reason": "boss_defeated", "player_dead": False},
                {"boss": "glaciertitan", "map": "frostvale", "boss_defeated": False, "finish_reason": "player_dead", "player_dead": True},
            ],
        }
        result = normalize_report("offline_story_scout", report, self.path)
        self.assertEqual(result["outcome"]["status"], "failed")
        self.assertEqual(result["coverage"]["bosses_defeated"], ["boss"])

    def test_empty_scout_is_not_run(self):
        report = {"class": "warrior", "bosses_tested": 0, "bosses_defeated": 0, "all_defeated": False, "results": []}
        result = normalize_report("offline_story_scout", report, self.path)
        self.assertEqual(result["outcome"]["status"], "not_run")

    def test_passed_chapter_journey_does_not_claim_full_game(self):
        report = {
            "hero_class": "mage", "journey_status": "passed", "wall_seconds": 300,
            "steps_completed": 42, "combat_samples": 3,
            "boss_encounters": [{"type": "anvilward", "defeated": True}],
            "map_visits_observed": ["village", "forest", "emberforge"],
            "assertions": {"passed": ["boss_defeated"], "failed": []},
            "screenshots": [{"file": "final.png", "file_present": True}],
            "player_action_evidence": ["PLAYER_AGENT_ACTIONS"],
            "full_game_completion": {"confirmed": False, "evidence_marker": None},
            "review_limits": ["Chapter I–II only"],
            "qa_issues": [],
        }
        result = normalize_report("journey_report", report, self.path)
        self.assertEqual(result["outcome"]["status"], "passed")
        self.assertEqual(result["outcome"]["campaign_completion"], "not_confirmed")
        self.assertEqual(result["coverage"]["screenshot_count"], 1)

    def test_campaign_completion_requires_explicit_true_ending_marker(self):
        report = {
            "hero_class": "warrior", "journey_status": "passed",
            "full_game_completion": {"confirmed": True, "evidence_marker": None},
        }
        with self.assertRaises(ValueError):
            normalize_report("journey_report", report, self.path)

    def test_manifest_validation_rejects_false_campaign_claim(self):
        manifest = {
            "schema_id": "divslayer.qa-run", "schema_version": 1,
            "run": {}, "scope": {}, "outcome": {
                "status": "passed", "campaign_completion": "confirmed",
                "campaign_completion_evidence": "boss_defeated"
            },
            "coverage": {}, "metrics": {}, "evidence": {}, "limitations": [],
        }
        with self.assertRaises(ValueError):
            validate_manifest(manifest)


if __name__ == "__main__":
    unittest.main()
