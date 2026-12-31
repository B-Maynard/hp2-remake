"""Regression tests for the localization gate. Use unittest discovery in this directory."""

import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import check_localization as check


class LocalizationTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for name in ("CONTENT_DIR", "GAME_DIR"):
            override = patch.object(check, name, self.root)
            override.start()
            self.addCleanup(override.stop)
        self.errors = []

    def test_invalid_source_entries(self):
        self.root.joinpath("dialogue_en.json").write_text(json.dumps({
            "empty": [],
            "missing": [{"speaker": "A", "duration": 3}],
            "invalid": [{"speaker": "A", "duration": True, "text": "Hi"}],
            "bad": [None],
        }))
        check.load_tables("dialogue", self.errors)
        self.assertEqual(len(self.errors), 4)

    def test_format_order_and_missing_keys(self):
        self.root.joinpath("scene.gd").write_text('label.text = SessionManager.ui("missing")')
        check.check_ui({"en": {"score": "%s %d%%"}, "fr": {"score": "%d %s%%"}},
                       {"en": {}, "fr": {}}, self.errors)
        self.assertTrue(any("format placeholders" in e for e in self.errors))
        self.assertTrue(any("unknown ui key missing" in e for e in self.errors))

    def test_dialogue_token_and_speaker(self):
        beat = {"speaker": "A", "text": "Score {points}", "duration": 2}
        other = dict(beat, speaker="B", text="Score")
        check.check_parity({"en": {"end": [beat]}, "fr": {"end": [other]}}, self.errors, [])
        self.assertEqual(len(self.errors), 2)

    def test_readability_includes_speaker(self):
        beat = {"speaker": "A", "text": "123456789012345", "duration": 1}
        findings = check.check_readability({"en": {"start": [beat]}}, 17, 1, 42, True, self.errors, [])
        self.assertEqual(findings[0]["chars"], 18)
        self.assertEqual(len(self.errors), 1)

    def test_readability_uses_display_name_without_changing_identity(self):
        beat = {"speaker": "A", "speaker_name": "Directeur", "text": "Bonjour", "duration": 1}
        findings = check.check_readability({"fr": {"start": [beat]}}, 17, 1, 42, True, self.errors, [])
        self.assertEqual(findings[0]["chars"], 18)
        self.assertEqual(beat["speaker"], "A")

    def test_pseudo_preserves_tokens(self):
        self.assertIn("%s %.1f %d%% {points}", check.pseudo_text("Score %s %.1f %d%% {points}"))
