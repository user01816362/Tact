"""Exercise archive rules in memory on the Actions runner."""
import io
import stat
import unittest
import zipfile

from reuse import validate_entries


class ArchiveRules(unittest.TestCase):
    def validate(self, extra, mode=stat.S_IFREG):
        with zipfile.ZipFile(io.BytesIO(), "w") as package:
            package.writestr("Test.framework/Info.plist", b"")
            item = zipfile.ZipInfo(extra)
            item.external_attr = mode << 16
            package.writestr(item, b"")
            validate_entries(package, "Test.framework")

    def test_framework(self):
        self.validate("Test.framework/Plugins/Plugin.dylib")

    def test_rejects_unsafe_paths_and_duplicates(self):
        for path in ["/root", "Other.framework/a", "Test.framework/../out",
                     "Test.framework//file", "Test.framework/info.plist"]:
            with self.subTest(path=path), self.assertRaises(ValueError):
                self.validate(path)

    def test_rejects_links(self):
        with self.assertRaises(ValueError):
            self.validate("Test.framework/Plugins/link", stat.S_IFLNK)


if __name__ == "__main__":
    unittest.main()
