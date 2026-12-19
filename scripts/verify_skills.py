#!/usr/bin/env python3
"""Check the pinned repo-local skill installation without executing its scripts."""

import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import sys
from urllib.parse import unquote, urlparse

try:
    import yaml
except ImportError:
    sys.exit("Install scripts/skill-verification-requirements.txt in the local verification venv. See docs/skills/README.md.")


ROOT = Path(__file__).resolve().parents[1]
SKILLS = ROOT / ".agents/skills"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--inventory-only", action="store_true", help="Verify the installed library after authorized implementation has started, without the original installation-only Phase 01 gate.")
    args = parser.parse_args()
    lock = json.loads((ROOT / ".agents/skills.lock.json").read_text())
    catalog = json.loads((ROOT / ".agents/catalog.json").read_text())
    errors, checked_links, checked_hashes = [], 0, 0
    declared_names, extensions = [], Counter()
    expected_files = {}
    standard_keys = {"name", "description", "license", "allowed-tools", "metadata"}
    for entry in lock["skills"]:
        folder = ROOT / entry["installed_path"]
        source = folder / "SKILL.md"
        if not source.is_file():
            errors.append("Missing skill: " + entry["name"])
            continue
        text = source.read_text()
        frontmatter = re.match(r"^---\r?\n(.*?)\r?\n---(?:\r?\n|$)", text, re.DOTALL)
        data = yaml.safe_load(frontmatter[1]) if frontmatter else None
        if not isinstance(data, dict):
            errors.append("Invalid YAML frontmatter: " + entry["name"])
            continue
        name, description = data.get("name"), data.get("description")
        declared_names.append(name)
        if not isinstance(name, str) or not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", name) or len(name) > 64:
            errors.append("Invalid skill name: " + entry["name"])
        if name != folder.name or name != entry["name"]:
            errors.append("Name and installed folder differ: " + entry["name"])
        if not isinstance(description, str) or not 0 < len(description.strip()) <= 1024:
            errors.append("Missing or invalid description: " + entry["name"])
        if not text[frontmatter.end():].strip():
            errors.append("Empty skill body: " + entry["name"])
        if "disable-model-invocation" in data and not isinstance(data["disable-model-invocation"], bool):
            errors.append("Invalid invocation flag: " + entry["name"])
        extensions.update(set(data) - standard_keys)
        if not re.fullmatch(r"[a-f0-9]{40}", entry["revision"]):
            errors.append("Source is not pinned: " + entry["name"])
        if not list(folder.glob("*LICENSE*")) and not list(folder.glob("*LICENCE*")):
            errors.append("Missing license notice: " + entry["name"])
        expected_files.update(entry["files"])
        visible = re.sub(r"```.*?```", "", text, flags=re.DOTALL)
        for match in re.finditer(r"!?\[[^\]]*\]\(([^\s)]+)\)", visible):
            ref = match[1]
            url = urlparse(ref)
            if url.scheme or url.netloc or not url.path or any(x in ref for x in ["*", "{", "<"]):
                continue
            target = (folder / unquote(url.path)).resolve()
            checked_links += 1
            if not target.is_relative_to(ROOT) or not target.exists():
                errors.append("Missing local reference in " + entry["name"] + ": " + ref)

    counts = Counter(declared_names)
    errors.extend("Duplicate skill name: " + str(name) for name, count in counts.items() if count != 1)
    discovered = set(SKILLS.rglob("SKILL.md"))
    expected = {ROOT / entry["installed_path"] / "SKILL.md" for entry in lock["skills"]}
    if discovered != expected:
        errors.append("Discovered skills differ from the locked installation, including nested duplicates.")
    expected_files.update(lock["support_files"])
    for path, expected_hash in expected_files.items():
        file = ROOT / path
        if not file.is_file() or file.is_symlink():
            errors.append("Missing file or unexpected symbolic link: " + path)
            continue
        checked_hashes += 1
        if hashlib.sha256(file.read_bytes()).hexdigest() != expected_hash:
            errors.append("Checksum mismatch: " + path)
    actual_files = {str(p.relative_to(ROOT)) for p in SKILLS.rglob("*") if p.is_file()}
    locked_skill_files = {p for entry in lock["skills"] for p in entry["files"]}
    if actual_files != locked_skill_files:
        errors.append("Untracked or missing files inside installed skill packages.")
    for source in lock["sources"]:
        if not source.get("license_files") or not re.fullmatch(r"[a-f0-9]{40}", source["revision"]):
            errors.append("Missing source pin or license: " + source["repository"])
    for entry in catalog["entries"]:
        if entry.get("status") not in {"installed", "link_only"}:
            errors.append("Unresolved catalog entry: " + entry["title"])
        for skill in entry.get("installed_skills", []):
            if skill not in declared_names:
                errors.append("Catalog points to an absent skill: " + skill)

    phase_status = json.loads((ROOT / "docs/phase-status.json").read_text())
    phase_01_untouched = (phase_status["phase_01_started"] is False
                          and phase_status["phases"][1]["status"] == "not_started")
    if not args.inventory_only and not phase_01_untouched:
        errors.append("Phase 01 started during a skills-only installation.")
    report = {
        "checked_at_utc": datetime.now(timezone.utc).isoformat(),
        "passed": not errors, "unique_installed_skills": len(declared_names),
        "source_repositories_preserved": len(lock["sources"]),
        "catalog_entries_resolved": len(catalog["entries"]),
        "link_only_entries": len(lock["excluded"]),
        "checked_file_hashes": checked_hashes, "checked_local_skill_links": checked_links,
        "upstream_extension_keys_preserved": dict(sorted(extensions.items())),
        "phase_01_untouched": phase_01_untouched,
        "mode": "inventory-only" if args.inventory_only else "installation-only",
        "authorized_phase": phase_status["authorized_phase"],
        "third_party_scripts_executed": False,
        "global_skills_or_model_configuration_changed": False,
        "limitations": [
            "Static package validation and file integrity, not a guarantee of instruction quality.",
            "Third-party frontmatter extensions are preserved. Unsupported host-specific fields may be ignored.",
            "External CLIs, APIs, model roles, hooks, and provider-specific workflows were not activated or runtime-tested."
        ],
        "errors": errors,
        "command": "build/skill-install/venv/bin/python scripts/verify_skills.py" + (" --inventory-only" if args.inventory_only else "")
    }
    (ROOT / "docs/skills/verification.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({k: v for k, v in report.items() if k not in {"upstream_extension_keys_preserved", "limitations"}}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
