"""Tests for tools/check-doc-index.py."""

import importlib.util
from pathlib import Path
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "tools" / "check-doc-index.py"
SPEC = importlib.util.spec_from_file_location("check_doc_index", SCRIPT)
check_doc_index = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(check_doc_index)


class DocIndexTests(unittest.TestCase):
    def check(self, files):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name, text in files.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(text, encoding="utf-8")
            return check_doc_index.problems(root)

    def test_indexed_documents_pass(self):
        self.assertEqual(self.check({
            "docs/README.md": "[adr](adr/README.md) [a](hardware/a.md#part)",
            "docs/adr/README.md": "[one](ADR-0001-one.md)",
            "docs/adr/ADR-0001-one.md": "# One",
            "docs/hardware/a.md": "# A",
        }), [])

    def test_missing_entries_are_named(self):
        found = self.check({
            "docs/README.md": "[adr](adr/README.md) [record](adr/ADR-0001-one.md)",
            "docs/adr/README.md": "# Records",
            "docs/adr/ADR-0001-one.md": "# One",
            "docs/hardware/a.md": "# A",
        })
        self.assertEqual(found, [
            "docs/adr/ADR-0001-one.md: not linked from docs/adr/README.md",
            "docs/hardware/a.md: not linked from docs/README.md",
        ])

    def test_document_directly_under_docs_is_refused(self):
        found = self.check({
            "docs/README.md": "[adr](adr/README.md) [loose](loose.md)",
            "docs/adr/README.md": "# Records",
            "docs/loose.md": "# Loose",
        })
        self.assertEqual(found, ["docs/loose.md: move it into a directory; see docs/README.md"])

    def test_missing_index_is_reported(self):
        self.assertEqual(self.check({"docs/README.md": "text"}),
                         ["docs/adr/README.md: index is missing"])


if __name__ == "__main__":
    unittest.main()
