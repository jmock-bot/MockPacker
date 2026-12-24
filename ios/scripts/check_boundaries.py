#!/usr/bin/env python3
"""Fails when an iOS package uses something its place in the architecture doesn't allow.

The table is the one in docs/adr/0002-swiftui-app.md. Changing it is an
architecture change, so update both together.
"""
import re
import sys
from pathlib import Path

ALLOWED = {
    "MockPackerContracts": set(),
    "MockPackerCore": {"MockPackerContracts"},
    "MockPackerData": {"MockPackerContracts", "MockPackerCore"},
    "MockPackerUIStyle": set(),
    "MockPackerTripUI": {"MockPackerContracts", "MockPackerCore", "MockPackerUIStyle"},
    "MockPackerCollaborationUI": {"MockPackerContracts", "MockPackerCore", "MockPackerUIStyle"},
}
MAY_USE_OUTSIDE_PACKAGES = {"MockPackerData"}
PORTABLE = {"MockPackerContracts", "MockPackerCore", "MockPackerData"}
UI_FRAMEWORKS = {"SwiftUI", "UIKit"}

IMPORT = re.compile(r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|package|internal|private|fileprivate)\s+)?"
                    r"import\s+(?:(?:struct|class|enum|protocol|func|var|let|typealias)\s+)?(\w+)", re.M)
LOCAL_DEPENDENCY = re.compile(r'\.package\([^)]*path:\s*"([^"]+)"')
OUTSIDE_DEPENDENCY = re.compile(r'\.package\([^)]*(?:url|id):\s*"([^"]+)"')


def problems(root: Path):
    for package in sorted(p for p in root.iterdir() if (p / "Package.swift").exists()):
        name = package.name
        if name not in ALLOWED:
            yield f"{name}: not in the package table"
            continue
        manifest = (package / "Package.swift").read_text()
        for path in LOCAL_DEPENDENCY.findall(manifest):
            if Path(path).name not in ALLOWED[name]:
                yield f"{name}/Package.swift: must not depend on {Path(path).name}"
        if name not in MAY_USE_OUTSIDE_PACKAGES:
            for url in OUTSIDE_DEPENDENCY.findall(manifest):
                yield f"{name}/Package.swift: outside packages belong in MockPackerData, not here ({url})"
        for source in sorted((package / "Sources").rglob("*.swift")):
            for module in IMPORT.findall(source.read_text()):
                ours = module.startswith("MockPacker") and module != name
                if ours and module not in ALLOWED[name]:
                    yield f"{source.relative_to(root)}: must not import {module}"
                if module == "Supabase" and name not in MAY_USE_OUTSIDE_PACKAGES:
                    yield f"{source.relative_to(root)}: only MockPackerData may import Supabase"
                if module in UI_FRAMEWORKS and name in PORTABLE:
                    yield f"{source.relative_to(root)}: {name} must build without {module}"


if __name__ == "__main__":
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "Packages"
    found = list(problems(root))
    print("\n".join(found) or "Package boundaries are respected.")
    sys.exit(bool(found))
