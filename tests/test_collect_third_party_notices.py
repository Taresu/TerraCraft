import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import collect_third_party_notices as notices  # noqa: E402


class FakeDist:
    def __init__(self, root, name, version, license_value, files):
        self.root = root
        self.version = version
        self.files = files
        self.metadata = mock.MagicMock()
        self.metadata.__getitem__.side_effect = {"Name": name}.get
        self.metadata.get.side_effect = {"License": license_value}.get
        self.metadata.get_all.return_value = []
        for item in files:
            path = root / item
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(f"text of {item}", encoding="utf-8")

    def locate_file(self, item):
        return self.root / item


class NoticesTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)
        self.site = self.tmp / "site-packages"
        self.dist = self.tmp / "dist"
        self.work = self.tmp / "build"
        self.work.mkdir()
        for name in ("Guide2Achieve.exe", "_internal/Qt6Core.dll", "_internal/avcodec-63.dll", "_internal/_ssl.pyd", "_internal/mystery.dll"):
            path = self.dist / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"x")
        self.python_license = self.tmp / "LICENSE.txt"
        self.python_license.write_text("PSF", encoding="utf-8")
        self.dists = [
            FakeDist(self.site, "vdf", "3.4", "MIT", ["vdf/__init__.py", "vdf-3.4.dist-info/LICENSE"]),
            FakeDist(self.site, "PySide6_Essentials", "6.12.0", "x", ["PySide6/QtCore.pyd", "pyside6_essentials-6.12.0.dist-info/licenses/LicenseRef-Qt-Commercial.txt"]),
            FakeDist(self.site, "pytest", "9", "MIT", ["pytest/__init__.py", "pytest-9.dist-info/LICENSE"]),
            FakeDist(self.site, "pyinstaller", "6", "GPL-2.0-or-later with exception", ["PyInstaller/__init__.py", "pyinstaller-6.dist-info/COPYING.txt"]),
            FakeDist(self.site, "guide2achieve", "0.5.0", "GPL-3.0-only", ["guide2achieve/app.py"]),
        ]
        self.write_toc(["vdf/__init__.py", "PySide6/QtCore.pyd", "guide2achieve/app.py"])

    def write_toc(self, files):
        entries = [(name, str(self.site / name), "PYMODULE") for name in files]
        (self.work / "PYZ-00.toc").write_text(repr(("out.pyz", entries, {"a": 1})), encoding="utf-8")

    def collect(self):
        with mock.patch.object(notices.metadata, "distributions", return_value=self.dists):
            return notices.collect(self.dist, self.work, ROOT / "licenses", ROOT / "LICENSE", self.python_license)

    def test_lists_only_what_was_bundled(self):
        packages, natives, unknown = self.collect()
        self.assertEqual(packages, ["pyinstaller", "pyside6-essentials", "vdf"])
        self.assertEqual(len(natives), 3)
        self.assertEqual(unknown, ["_internal/mystery.dll"])
        text = (self.dist / "THIRD-PARTY-NOTICES.txt").read_text(encoding="utf-8")
        self.assertIn("vdf 3.4", text)
        self.assertIn("NOT IDENTIFIED", text)
        self.assertNotIn("pytest", text)
        names = {path.name for path in (self.dist / "licenses").iterdir()}
        self.assertTrue({"LGPL-3.0.txt", "LGPL-2.1.txt", "GPL-3.0.txt", "python-LICENSE.txt", "vdf-LICENSE"} <= names)
        self.assertFalse([name for name in names if "Commercial" in name])

    def test_file_shared_by_wheels_does_not_add_the_ones_left_out(self):
        self.dists[1].files.append("PySide6/__init__.py")
        self.dists.append(FakeDist(self.site, "PySide6_WebEngine", "6.12.0", "", ["PySide6/__init__.py", "PySide6/QtWebEngineCore.pyd"]))
        self.write_toc(["PySide6/__init__.py", "PySide6/QtCore.pyd"])
        packages, _, _ = self.collect()
        self.assertEqual(packages, ["pyinstaller", "pyside6-essentials"])

    def test_package_without_license_stops_the_build(self):
        self.dists.append(FakeDist(self.site, "mystery", "1", "", ["mystery/__init__.py"]))
        self.write_toc(["mystery/__init__.py"])
        with self.assertRaises(SystemExit):
            self.collect()


if __name__ == "__main__":
    unittest.main()
