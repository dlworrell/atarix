#!/usr/bin/env python3
"""Check that every document under docs/ is indexed and has a home.

- Every document is linked from docs/README.md. Architecture decision records
  are linked from docs/adr/README.md instead.
- docs/README.md is the only document directly under docs/.

Broken links are the job of check-md-links.py.
"""

from __future__ import annotations

from pathlib import Path
import re
import sys
from urllib.parse import unquote

LINK_RE = re.compile(r"(?<!!)\[[^\]]+\]\(([^)]+)\)")


def linked_documents(index: Path) -> set[Path]:
    """Return the local files that an index page links to."""
    links: set[Path] = set()
    for match in LINK_RE.finditer(index.read_text(encoding="utf-8")):
        target = unquote(match.group(1).split("#", 1)[0]).strip()
        if target and "://" not in target:
            links.add((index.parent / target).resolve())
    return links


def problems(root: Path) -> list[str]:
    docs = root.resolve() / "docs"
    main_index = docs / "README.md"
    adr_index = docs / "adr" / "README.md"
    found: list[str] = []

    for index in (main_index, adr_index):
        if not index.is_file():
            found.append(f"{index.relative_to(root.resolve())}: index is missing")
    if found:
        return found

    main_links = linked_documents(main_index)
    adr_links = linked_documents(adr_index)

    for path in sorted(docs.rglob("*.md")):
        name = path.relative_to(root.resolve()).as_posix()
        if path == main_index:
            continue
        if path.parent == docs:
            found.append(f"{name}: move it into a directory; see docs/README.md")
        is_record = path.parent == adr_index.parent and path != adr_index
        index, links = (adr_index, adr_links) if is_record else (main_index, main_links)
        if path not in links:
            found.append(f"{name}: not linked from {index.relative_to(root.resolve())}")
    return found


def main(argv: list[str]) -> int:
    """Check the given repository root, or this repository when none is given."""
    root = Path(argv[1]) if len(argv) > 1 else Path(__file__).resolve().parents[1]
    found = problems(root)
    for line in found:
        print(line)
    if found:
        return 1
    print("Every document under docs/ has a directory and is indexed.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
