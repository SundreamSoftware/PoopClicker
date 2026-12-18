"""Regression checks for the native launcher and store-listing icon assets."""
from pathlib import Path
import struct
import unittest

ROOT = Path(__file__).resolve().parents[2]
ICONS = ROOT / "godot/assets/icons"
STORE = ROOT / "public/assets/P2_store"
ANDROID = ROOT / "android/app/src/main/res"


def png_header(path):
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise ValueError(f"Not a PNG: {path}")
    return struct.unpack(">IIBB", data[16:26])


class LauncherIconsTest(unittest.TestCase):
    def test_native_layers_and_presets(self):
        for name, size, color_type in (
            ("ic_launcher.png", 192, 6),
            ("ic_launcher_foreground.png", 432, 6),
            ("ic_launcher_background.png", 432, 2),
        ):
            with self.subTest(name=name):
                self.assertEqual(png_header(ICONS / name), (size, size, 8, color_type))
        cfg = (ROOT / "godot/export_presets.cfg").read_text()
        for option, name in (
            ("main_192x192", "ic_launcher.png"),
            ("adaptive_foreground_432x432", "ic_launcher_foreground.png"),
            ("adaptive_background_432x432", "ic_launcher_background.png"),
        ):
            self.assertEqual(cfg.count(f'launcher_icons/{option}="res://assets/icons/{name}"'), 2)
        self.assertIn('application/icon="res://assets/icons/PoopClicker.ico"', cfg)
        ico = (ICONS / "PoopClicker.ico").read_bytes()
        reserved, kind, count = struct.unpack_from("<HHH", ico)
        self.assertEqual((reserved, kind, count), (0, 1, 7))
        frames = set()
        for i in range(count):
            w, h, _, _, _, _, size, offset = struct.unpack_from("<BBBBHHII", ico, 6 + 16 * i)
            frames.add((w or 256, h or 256))
            self.assertGreater(size, 0)
            self.assertLessEqual(offset + size, len(ico))
        self.assertEqual(frames, {(n, n) for n in (16, 24, 32, 48, 64, 128, 256)})

    def test_store_and_legacy_android_assets_are_synced(self):
        play = STORE / "png/ic_launcher_512.png"
        self.assertEqual(png_header(play), (512, 512, 8, 6))
        self.assertLessEqual(play.stat().st_size, 1024 * 1024)
        self.assertEqual(png_header(STORE / "steam/shortcut.png"), (256, 256, 8, 6))
        self.assertTrue((STORE / "steam/app-icon.jpg").read_bytes().startswith(b"\xff\xd8"))
        for density, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                              ("xxhdpi", 144), ("xxxhdpi", 192)):
            source = STORE / f"png/ic_launcher_{size}.png"
            self.assertEqual(png_header(source), (size, size, 8, 6))
            for variant in ("ic_launcher.png", "ic_launcher_round.png"):
                self.assertEqual(source.read_bytes(), (ANDROID / f"mipmap-{density}" / variant).read_bytes())
        self.assertEqual((ICONS / "ic_launcher.png").read_bytes(),
                         (STORE / "png/ic_launcher_192.png").read_bytes())
        for layer in ("foreground", "background"):
            source = STORE / f"png/ic_launcher_{layer}_432.png"
            self.assertEqual(source.read_bytes(), (ICONS / f"ic_launcher_{layer}.png").read_bytes())
            self.assertEqual(source.read_bytes(),
                             (ANDROID / f"drawable-nodpi/ic_launcher_{layer}_authored.png").read_bytes())


if __name__ == "__main__":
    unittest.main()
