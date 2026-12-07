import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import make_fake_backup  # noqa: E402
import mmbackup_reader as r  # noqa: E402


class ReaderTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.path = Path(cls.tmp.name) / "fake.mmbackup"
        make_fake_backup.build(cls.path)
        cls.data = r.read_backup(cls.path)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_counts_skip_removed(self):
        self.assertEqual(len(self.data["accounts"]), 3)
        self.assertEqual(len(self.data["transactions"]), 5)  # t4 supprimée
        self.assertEqual(len(self.data["transfers"]), 2)

    def test_balances_match(self):
        self.assertTrue(all(b["ok"] for b in self.data["balanceCheck"]), self.data["balanceCheck"])

    def test_default_category_name(self):
        cat = {c["uid"]: c for c in self.data["categories"]}
        self.assertTrue(cat["cat-courses"]["isDefault"])
        self.assertEqual(cat["cat-courses"]["displayTitle"], "Courses")
        self.assertEqual(cat["cat-repas"]["displayTitle"], "Repas")
        self.assertEqual(cat["cat-repas"]["limitAmount"], 15000)

    def test_links(self):
        tx = {t["uid"]: t for t in self.data["transactions"]}
        self.assertIsNone(tx["t5"]["categoryUid"])
        self.assertEqual(tx["t6"]["categoryUid"], "cat-repas")  # lien annulé ignoré
        self.assertIn("\n", tx["t2"]["comment"])

    def test_transfer_same_currency_fills_to_amount(self):
        tr = {t["uid"]: t for t in self.data["transfers"]}
        self.assertEqual(tr["tr1"]["toAmount"], 30000)
        self.assertEqual(tr["tr2"]["toAmount"], 10800)

    def test_private_tables_never_read(self):
        self.assertNotIn("user_profile", self.data)
        self.assertNotIn("sync_data", self.data)

    def test_bad_file(self):
        bad = Path(self.tmp.name) / "bad.mmbackup"
        bad.write_bytes(b"pas un zip")
        with self.assertRaises(r.BackupError):
            r.read_backup(bad)

    def test_source_is_not_modified(self):
        before = self.path.read_bytes()
        r.read_backup(self.path)
        self.assertEqual(before, self.path.read_bytes())


if __name__ == "__main__":
    unittest.main()
