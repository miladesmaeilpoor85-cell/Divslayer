import unittest

from policy import decide


def observation(**overrides):
    value = {
        "schema_version": 1,
        "player": {
            "x": 0.0, "y": 0.0, "hp": 100.0, "max_hp": 100.0,
            "dead": False, "potions": 2, "attack_ready": True,
            "dodge_ready": True, "block_ready": True, "ult_ready": False,
            "signature_ready": False, "sneaking": False, "spell_slots": [],
        },
        "enemies": [],
        "interactables": [],
    }
    value.update(overrides)
    return value


class OfflinePolicyTests(unittest.TestCase):
    def test_invalid_or_missing_observation_never_emits_input(self):
        self.assertEqual(decide(None), {"type": "none", "reason": "invalid_observation"})
        bad = observation()
        bad["player"]["x"] = float("nan")
        self.assertEqual(decide(bad)["type"], "none")

    def test_dodges_away_from_active_boss_telegraph(self):
        obs = observation(enemies=[{
            "id": "boss", "x": 20, "y": 0, "targetable": True,
            "telegraph": {"active": True, "x": -10, "y": 0, "radius": 40, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.15},
        }])
        action = decide(obs)
        self.assertEqual(action["type"], "dodge")
        self.assertLessEqual(abs(action["x"]), 1.0)
        self.assertLessEqual(abs(action["y"]), 1.0)
        self.assertGreater(action["x"], 0.0)

    def test_dodges_telegraph_even_when_boss_is_untargetable(self):
        obs = observation(enemies=[{
            "id": "boss", "x": 20, "y": 0, "targetable": False,
            "telegraph": {"active": True, "x": -10, "y": 0, "radius": 40, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.15},
        }])
        action = decide(obs)
        self.assertEqual(action["type"], "dodge")
        self.assertEqual(action["reason"], "leave_boss_telegraph")
        self.assertGreater(action["x"], 0.0)

    def test_moves_out_early_before_spending_dodge_iframes(self):
        obs = observation(enemies=[{
            "id": "boss", "x": 30, "y": 0, "targetable": True,
            "telegraph": {"active": True, "x": -20, "y": 0, "radius": 40, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.6},
        }])
        action = decide(obs)
        self.assertEqual(action["type"], "move")
        self.assertEqual(action["reason"], "evade_telegraph_early")
        self.assertGreater(action["x"], 0.0)

    def test_moves_out_of_telegraph_when_dodge_is_unavailable(self):
        player = observation()["player"]
        player["dodge_ready"] = False
        obs = observation(player=player, enemies=[{
            "id": "boss", "x": 10, "y": 0, "targetable": True,
            "telegraph": {"active": True, "x": 0, "y": 0, "radius": 50, "escape_x": 0.0, "escape_y": -1.0, "remaining": 0.4},
        }])
        action = decide(obs)
        self.assertEqual(action["type"], "move")
        self.assertEqual(action["y"], -1.0)

    def test_uses_perfect_parry_window_when_dodge_is_unavailable(self):
        player = observation()["player"]
        player["dodge_ready"] = False
        player["block_ready"] = True
        obs = observation(player=player, enemies=[{
            "id": "boss", "x": 20, "y": 0, "targetable": True,
            "telegraph": {"active": True, "x": 0, "y": 0, "radius": 50, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.10},
        }])
        self.assertEqual(decide(obs)["type"], "block")
        self.assertEqual(decide(obs)["reason"], "perfect_parry_window")

    def test_does_not_parry_early_or_without_guard(self):
        player = observation()["player"]
        player["dodge_ready"] = False
        player["block_ready"] = False
        obs = observation(player=player, enemies=[{
            "id": "boss", "x": 20, "y": 0, "targetable": True,
            "telegraph": {"active": True, "x": 0, "y": 0, "radius": 50, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.10},
        }])
        self.assertEqual(decide(obs)["type"], "move")
        player["block_ready"] = True
        obs["enemies"][0]["telegraph"]["remaining"] = 0.35
        self.assertEqual(decide(obs)["type"], "move")

    def test_redirects_escape_when_direct_path_hits_map_boundary(self):
        player = observation()["player"]
        player["x"] = 1125.0
        player["y"] = 400.0
        obs = observation(
            player=player,
            bounds={"min_x": 13.0, "min_y": 34.0, "max_x": 1132.0, "max_y": 800.0},
            enemies=[{
                "id": "boss", "x": 1050.0, "y": 400.0, "targetable": True,
                "telegraph": {"active": True, "x": 1050.0, "y": 400.0, "radius": 100.0, "escape_x": 1.0, "escape_y": 0.0, "remaining": 0.5},
            }],
        )
        action = decide(obs)
        self.assertEqual(action["type"], "move")
        self.assertGreater(action["x"], 0.0)
        self.assertGreater(abs(action["y"]), 0.1)

    def test_rejects_invalid_map_bounds(self):
        obs = observation(bounds={"min_x": 10.0, "min_y": 10.0, "max_x": 5.0, "max_y": 100.0})
        self.assertEqual(decide(obs)["reason"], "invalid_observation")

    def test_holds_attack_range_during_cooldown(self):
        player = observation()["player"]
        player["attack_ready"] = False
        action = decide(observation(player=player, enemies=[{"id": "near", "x": 20, "y": 0}]))
        self.assertEqual(action["type"], "none")
        self.assertEqual(action["reason"], "hold_attack_range_during_cooldown")

    def test_heals_below_threshold_when_potion_available(self):
        player = observation()["player"]
        player.update(hp=30, potions=1)
        self.assertEqual(decide(observation(player=player))["type"], "heal")

    def test_does_not_heal_without_potion(self):
        player = observation()["player"]
        player.update(hp=10, potions=0)
        self.assertNotEqual(decide(observation(player=player))["type"], "heal")

    def test_attacks_nearest_target_in_range(self):
        obs = observation(enemies=[
            {"id": "far", "x": 100, "y": 0},
            {"id": "near", "x": 20, "y": 0},
        ])
        action = decide(obs)
        self.assertEqual(action["type"], "attack")
        self.assertEqual(action["target_id"], "near")

    def test_moves_toward_target_when_out_of_range(self):
        action = decide(observation(enemies=[{"id": "far", "x": 200, "y": 0}]))
        self.assertEqual(action["type"], "move")
        self.assertEqual(action["x"], 1.0)
        self.assertEqual(action["y"], 0.0)

    def test_ignores_untargetable_enemy_and_interacts(self):
        obs = observation(
            enemies=[{"id": "hidden", "x": 1, "y": 0, "targetable": False}],
            interactables=[{"id": "chest", "x": 10, "y": 0}],
        )
        self.assertEqual(decide(obs)["target_id"], "chest")
        self.assertEqual(decide(obs)["type"], "interact")

    def test_actionless_when_player_dead(self):
        player = observation()["player"]
        player["dead"] = True
        self.assertEqual(decide(observation(player=player))["reason"], "player_dead")

    def test_rejects_out_of_range_policy_configuration(self):
        self.assertEqual(decide(observation(), heal_threshold=2)["type"], "none")

    def test_mage_casts_ranged_bolt_instead_of_melee(self):
        player = observation()["player"]
        player["spell_slots"] = [{"id": "bolt", "ready": True}, {"id": "nova", "ready": True}]
        obs = observation(player=player, **{"class": "mage"}, enemies=[{"id": "boss", "x": 180, "y": 0}])
        action = decide(obs)
        self.assertEqual(action["type"], "cast")
        self.assertEqual(action["slot"], 0)

    def test_mage_uses_nova_only_at_close_range(self):
        player = observation()["player"]
        player["spell_slots"] = [{"id": "bolt", "ready": True}, {"id": "nova", "ready": True}]
        obs = observation(player=player, **{"class": "mage"}, enemies=[{"id": "boss", "x": 50, "y": 0}])
        action = decide(obs)
        self.assertEqual(action["type"], "cast")
        self.assertEqual(action["slot"], 1)

    def test_mage_uses_ultimate_when_ready(self):
        player = observation()["player"]
        player.update(ult_ready=True, spell_slots=[{"id": "bolt", "ready": True}])
        obs = observation(player=player, **{"class": "mage"}, enemies=[{"id": "boss", "x": 180, "y": 0}])
        self.assertEqual(decide(obs)["type"], "ultimate")

    def test_rogue_prepares_stealth_before_signature_arrow(self):
        player = observation()["player"]
        player["signature_ready"] = True
        obs = observation(player=player, **{"class": "rogue"}, enemies=[{"id": "boss", "x": 180, "y": 0}])
        self.assertEqual(decide(obs)["type"], "sneak")
        player["sneaking"] = True
        self.assertEqual(decide(obs)["type"], "signature")

    def test_rogue_keeps_boss_at_ranged_arrow_distance(self):
        player = observation()["player"]
        player["signature_ready"] = False
        close = observation(player=player, **{"class": "rogue"}, enemies=[{"id": "boss", "x": 140, "y": 0, "boss": True}])
        middle = observation(player=player, **{"class": "rogue"}, enemies=[{"id": "boss", "x": 230, "y": 0, "boss": True}])
        far = observation(player=player, **{"class": "rogue"}, enemies=[{"id": "boss", "x": 300, "y": 0, "boss": True}])
        close_action = decide(close)
        self.assertEqual(close_action["type"], "move")
        self.assertEqual(close_action["reason"], "rogue_keep_boss_at_range")
        self.assertLess(close_action["x"], 0.0)
        self.assertEqual(decide(middle)["reason"], "rogue_hold_arrow_range")
        far_action = decide(far)
        self.assertEqual(far_action["reason"], "rogue_approach_arrow_range")
        self.assertGreater(far_action["x"], 0.0)

    def test_rogue_attacks_summoned_add_in_melee_range(self):
        player = observation()["player"]
        player["signature_ready"] = False
        obs = observation(
            player=player,
            **{"class": "rogue"},
            enemies=[
                {"id": "add", "x": 30, "y": 0, "boss": False},
                {"id": "boss", "x": 230, "y": 0, "boss": True},
            ],
        )
        action = decide(obs)
        self.assertEqual(action["type"], "attack")
        self.assertEqual(action["target_id"], "add")

    def test_rogue_casts_bolt_at_ranged_boss(self):
        player = observation()["player"]
        player.update(signature_ready=False, spell_slots=[{"id": "bolt", "ready": True}, {"id": "nova", "ready": False}])
        obs = observation(player=player, **{"class": "rogue"}, enemies=[{"id": "boss", "x": 230, "y": 0, "boss": True}])
        action = decide(obs)
        self.assertEqual(action["type"], "cast")
        self.assertEqual(action["slot"], 0)
        self.assertEqual(action["reason"], "rogue_bolt_ranged")

    def test_paladin_uses_fire_walk_only_in_range(self):
        player = observation()["player"]
        player["signature_ready"] = True
        close = observation(player=player, **{"class": "paladin"}, enemies=[{"id": "boss", "x": 80, "y": 0}])
        far = observation(player=player, **{"class": "paladin"}, enemies=[{"id": "boss", "x": 180, "y": 0}])
        self.assertEqual(decide(close)["type"], "signature")
        self.assertEqual(decide(far)["type"], "move")

    def test_every_class_uses_ready_ultimate(self):
        for hero_class in ("warrior", "mage", "rogue", "paladin"):
            player = observation()["player"]
            player["ult_ready"] = True
            obs = observation(player=player, **{"class": hero_class}, enemies=[{"id": "boss", "x": 180, "y": 0}])
            self.assertEqual(decide(obs)["type"], "ultimate")

    def test_rogue_uses_earlier_healing_threshold(self):
        player = observation()["player"]
        player.update(hp=29, max_hp=38, potions=1)
        obs = observation(player=player, **{"class": "rogue"})
        self.assertEqual(decide(obs)["type"], "heal")

    def test_rejects_malformed_spell_slot(self):
        player = observation()["player"]
        player["spell_slots"] = [{"id": "bolt", "ready": "yes"}]
        self.assertEqual(decide(observation(player=player))["reason"], "invalid_observation")


if __name__ == "__main__":
    unittest.main()
