"""Pruebas de los datos de las tarjetas, sin dispositivos ni MPRIS simulados en producción."""
import unittest
from importlib.machinery import SourceFileLoader
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
snapshot = SourceFileLoader("widget_snapshot", str(ROOT / "scripts/dylanos-widget-snapshot")).load_module()


class SnapshotTest(unittest.TestCase):
    def test_cpu_does_not_duplicate_guest(self):
        first = snapshot.cpu_counters("cpu 100 20 30 100 10 3 4 0 40 2")
        second = snapshot.cpu_counters("cpu 140 20 30 160 10 3 4 0 65 2")
        self.assertEqual(snapshot.cpu_percent(first, second), 40)
        self.assertIsNone(snapshot.cpu_percent(second, first))

    def test_memory_used_and_unknown(self):
        self.assertEqual(snapshot.memory("MemTotal: 8192000 kB\nMemAvailable: 4096000 kB"), (4000, 50))
        self.assertEqual(snapshot.memory("MemTotal: 8192000 kB"), (None, None))
        self.assertEqual(snapshot.format_uptime(90061), "1 d 1 h 1 min")

    def test_media_no_player_clears_metadata(self):
        with patch.object(snapshot, "command", return_value=None):
            self.assertEqual(snapshot.media(), {"available":False, "playing":False, "title":"", "artist":"", "art":""})

    def test_media_reads_real_mpris_contract(self):
        def player(*args):
            return {"status":"Playing", "title":"Track", "artist":"Artist",
                    "mpris:artUrl":"https://example.invalid/art.jpg"}.get(args[-1])
        with patch.object(snapshot,"command",side_effect=player):
            value=snapshot.media()
        self.assertTrue(value["playing"])
        self.assertEqual(value["title"],"Track")
        self.assertEqual(value["art"],"")  # no fetching remote album art
