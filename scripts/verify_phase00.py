#!/usr/bin/env python3
"""Verify the Phase 00 documents and local readiness before Phase 01 starts."""

from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
from urllib.parse import unquote, urlparse


ROOT = Path(__file__).resolve().parents[1]
RECORDS = ROOT / "docs/phase-00"
BUILD = ROOT / "build/phase-00"
CHECKS = []


def read_json(path):
    return json.loads((ROOT / path).read_text())


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check(name, passed, detail):
    CHECKS.append({"name": name, "passed": bool(passed), "detail": detail})


def run(command, timeout=45):
    result = subprocess.run(command, cwd=ROOT, text=True, capture_output=True, timeout=timeout)
    return {"command": command, "exit_code": result.returncode,
            "output": (result.stdout + result.stderr).strip()[:2500]}


def project_files():
    return sorted(p for p in ROOT.rglob("*") if p.is_file()
                  and not {".git", "build", "__pycache__", ".agents"}.intersection(p.relative_to(ROOT).parts))


def heading_ids(text):
    counts, identifiers, fenced = {}, set(), False
    for line in text.splitlines():
        if line.startswith("```"):
            fenced = not fenced
        if fenced or not re.match(r"#{1,6}\s", line):
            continue
        title = re.sub(r"^#{1,6}\s+", "", line)
        slug = re.sub(r"\s", "-", re.sub(r"[^\w\s-]", "", title.strip().lower()))
        count = counts.get(slug, 0)
        identifiers.add(slug + (f"-{count}" if count else ""))
        counts[slug] = count + 1
    return identifiers


def document_checks():
    contract = read_json("docs/project-contract.json")
    plan = read_json("docs/spec/references/plan.json")
    phase_status = read_json("docs/phase-status.json")
    screen_map = read_json("docs/spec/references/screen-map.json")
    manifest = read_json("docs/phase-00/spec-manifest.json")
    architecture, commercial = contract["architecture"], contract["commercial"]

    origin = run(["git", "config", "--get", "remote.origin.url"])
    check("repository_origin", origin["exit_code"] == 0 and origin["output"] == contract["repository"],
          "All project files are in the Clove checkout with the specified Git origin.")

    matches = (
        contract["repository"] == "https://github.com/karthiknadar1204/clove.git"
        and architecture["version"] == plan["architecture_version"] == "dodo-license-keys-v2"
        and architecture["cloud_database"] is None and architecture["app_account"] is False
        and architecture["app_login"] is False and plan["confirmed"]["app_login"] is False
        and plan["confirmed"]["cloud_database"] is None
        and architecture["custom_license_server"] is False and architecture["custom_signed_receipts"] is False
        and architecture["local_database"] == "SQLite" and architecture["secret_storage"] == "Keychain"
        and architecture["preferences"] == "UserDefaults" and architecture["provider_connections_preserved"] is True
        and set(architecture["providers"]) == {"EventKit", "Google Calendar", "Google Meet", "Zoom", "Microsoft Graph"}
        and commercial["price_usd"] == plan["confirmed"]["price_usd"] == 9
        and commercial["billing"] == plan["confirmed"]["billing"] == "one-time"
        and commercial["license_authority"] == plan["licensing"]["authority"] == "Dodo Payments"
        and commercial["merchant_credentials_in_app"] is False
        and contract["unresolved_policies"]["activation_limit"]["status"] == "proposed"
        and contract["unresolved_policies"]["offline_grace"]["status"] == "proposed"
        and contract["unresolved_policies"]["license_duration"] == "undecided"
        and contract["distribution"]["website_phase"] == "10"
    )
    check("product_contract", matches, "License-only architecture, provider scope, price, and unresolved policies match the approved input.")

    app_files = [str(p.relative_to(ROOT)) for p in project_files()
                 if p.suffix == ".swift" or ".xcodeproj" in p.parts or ".xcworkspace" in p.parts]
    phases = phase_status["phases"]
    boundary = (len(phases) == 13 and [p["id"] for p in phases] == [f"{n:02}" for n in range(13)]
                and phases[0]["status"] == "complete" and all(p["status"] == "not_started" for p in phases[1:])
                and phase_status["authorized_phase"] == contract["phase_boundary"]["authorized_phase"] == "00"
                and phase_status["phase_01_started"] is False
                and all(contract["phase_boundary"][k] is False for k in ["phase_01_started", "application_implementation_performed", "cloud_provisioning_performed"])
                and not app_files)
    check("phase_boundary", boundary, {"phase_01_started": False, "unexpected_app_files": app_files})

    bad_hashes = [path for path, expected in manifest["files"].items()
                  if not (ROOT / path).is_file() or digest(ROOT / path) != expected]
    actual = {str(p.relative_to(ROOT)) for p in (ROOT / "docs/spec").rglob("*") if p.is_file()}
    check("approved_snapshot_integrity", not bad_hashes and actual == set(manifest["files"]),
          {"files": len(actual), "changed_or_missing": bad_hashes})

    screen_ids = {s["id"] for s in screen_map["screens"]}
    owners = plan["approved_screen_owners"]
    phase_screens = [sid for p in plan["phases"] for sid in p["screens"]]
    design = contract["design"]
    preserved = (len(screen_map["screens"]) == len(screen_ids) == len(phase_screens) == 64
                 and set(phase_screens) == set(owners) == screen_ids and len(plan["phases"]) == 13
                 and design["form"] == "menu-bar" and design["approved"] is True
                 and design["screen_count"] == 64 and design["reference_width_points"] == 432
                 and design["light_accent"] == "#6b57cf" and design["dark_accent"] == "#bcaaff"
                 and owners["auth"] == "03"
                 and (ROOT / design["prototype"]).is_file()
                 and "#6b57cf" in (ROOT / "docs/spec/design/Approved-Menu-Bar-Fragment.html").read_text().lower())
    check("design_and_screen_coverage", preserved, "All 64 approved screens retain one owner; violet menu-bar design and provider authorization remain intact.")

    register = read_json("docs/source-license-register.json")
    license_errors, notice_count = [], 0
    for entry in [*register["entries"], register["prototype_dependency"]]:
        for label in ["license", "notice"]:
            if label + "_snapshot" not in entry:
                continue
            path = ROOT / entry[label + "_snapshot"]
            notice_count += 1
            if not path.is_file() or digest(path) != entry[label + "_sha256"]:
                license_errors.append(entry["name"] + " " + label)
    check("source_notice_integrity", not license_errors and len(register["entries"]) == 5
          and register["reference_app_implementation_copied"] is False,
          {"license_or_notice_files": notice_count, "errors": license_errors})

    errors, local_links = [], 0
    for path in [p for p in project_files() if p.suffix == ".md"]:
        content = path.read_text()
        if content.count("```") % 2:
            errors.append(str(path.relative_to(ROOT)) + ": unclosed code fence")
        no_code = re.sub(r"```.*?```", "", content, flags=re.DOTALL)
        for match in re.finditer(r"!?\[[^\]]*\]\(([^\s)]+)\)", no_code):
            url = urlparse(match[1])
            if url.scheme or url.netloc:
                continue
            target = (path.parent / unquote(url.path)).resolve() if url.path else path
            local_links += 1
            if not target.is_relative_to(ROOT):
                errors.append(str(path.relative_to(ROOT)) + ": link leaves the checkout: " + match[1])
            elif target == RECORDS / "verification.json" or target == RECORDS / "environment.json":
                continue
            elif not target.exists():
                errors.append(str(path.relative_to(ROOT)) + ": missing " + match[1])
            elif url.fragment and target.suffix == ".md" and url.fragment not in heading_ids(target.read_text()):
                errors.append(str(path.relative_to(ROOT)) + ": missing heading " + match[1])
    check("documentation_links", not errors, {"checked_local_links": local_links, "errors": errors})

    patterns = [r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----", r"ya29\.[A-Za-z0-9_-]{15,}",
                r"gh[pousr]_[A-Za-z0-9]{30,}", r"sk_(?:live|test)_[A-Za-z0-9]{20,}"]
    suspicious = []
    for path in project_files():
        relative = str(path.relative_to(ROOT))
        if path.suffix in {".p12", ".p8", ".pem"} or path.name == ".env" or path.name.startswith("client_secret") or path.name == "credentials.json":
            suspicious.append(relative)
        if path.suffix in {".md", ".json", ".txt", ".py", ".html", ".js"}:
            content = path.read_text()
            if any(re.search(pattern, content) for pattern in patterns):
                suspicious.append(relative)
    check("secret_hygiene", not suspicious, {"high_confidence_patterns_only": True, "flagged_paths": suspicious})

    ignored = ["build/phase-00/probe.swift", ".env", "client_secret_test.json", "credentials.json", "signing.p12"]
    result = run(["git", "check-ignore", "--", *ignored])
    check("gitignore_coverage", result["exit_code"] == 0 and set(result["output"].splitlines()) == set(ignored),
          "Compiler artifacts, environment secrets, downloaded credentials, and signing files are ignored.")


def environment_checks():
    environment = {"checked_on": "2026-11-23", "commands": {}, "optional_tools": {},
                   "credentials_exported": False, "cloud_provisioning_performed": False}
    commands = {
        "macos": ["sw_vers", "-productVersion"], "host_architecture": ["uname", "-m"],
        "xcode": ["xcodebuild", "-version"], "developer_directory": ["xcode-select", "-p"],
        "macos_sdk_version": ["xcrun", "--sdk", "macosx", "--show-sdk-version"],
        "swift": ["swift", "--version"], "git": ["git", "--version"],
        "github_cli": ["gh", "--version"], "python": ["python3", "--version"]
    }
    for name, command in commands.items():
        environment["commands"][name] = run(command)
    check("mac_development_toolchain", all(x["exit_code"] == 0 for x in environment["commands"].values()),
          "Xcode, Swift, the selected Mac SDK, Git, GitHub CLI, and Python commands succeed.")

    for name in ["gcloud", "gws", "gum", "node", "vercel", "codex"]:
        environment["optional_tools"][name] = {"installed": shutil.which(name) is not None,
                                               "service_permission_proven": False}
    identity_result = subprocess.run(["security", "find-identity", "-v", "-p", "codesigning"],
                                     cwd=ROOT, text=True, capture_output=True, timeout=20)
    environment["signing"] = {
        "query_exit_code": identity_result.returncode,
        "valid_identity_count": len(re.findall(r'^\s*\d+\)\s+[A-Fa-f0-9]+\s+"', identity_result.stdout, re.MULTILINE)),
        "developer_id_application_count": identity_result.stdout.count("Developer ID Application:"),
        "private_keys_accessed": False,
        "blocks_phase_00": False,
        "release_access_verification_phase": "11"
    }
    environment["external_access"] = {
        "github_initial_metadata_permission": "READ",
        "remote_write_verified": False,
        "google_cached_cli_identity_present_at_intake": True,
        "google_app_project_permissions_verified": False,
        "dodo_merchant_access_verified": False,
        "zoom_access_verified": False,
        "microsoft_access_verified": False,
        "public_provider_approval_submitted": False
    }
    BUILD.mkdir(parents=True, exist_ok=True)
    probe = BUILD / "framework_probe.swift"
    probe.write_text("import Foundation\nimport AppKit\nimport SwiftUI\nimport EventKit\nimport Security\nimport UserNotifications\nimport SQLite3\n")
    sdk = run(["xcrun", "--sdk", "macosx", "--show-sdk-path"])
    results = {}
    for architecture in read_json("docs/project-contract.json")["deployment"]["architectures_proposed"]:
        command = ["xcrun", "swiftc", "-typecheck", "-target", f"{architecture}-apple-macosx14.0",
                   "-sdk", sdk["output"], "-module-cache-path", "build/phase-00/module-cache",
                   "-module-name", "Phase00FrameworkProbe", "build/phase-00/framework_probe.swift"]
        result = run(command, timeout=180)
        results[architecture] = result
        check("framework_typecheck_" + architecture, result["exit_code"] == 0,
              "Native framework imports at macOS 14.0 deployment target. No app executable or Xcode project created.")
    environment["framework_typechecks"] = results
    environment["runtime_hardware_compatibility_verified"] = False
    (RECORDS / "environment.json").write_text(json.dumps(environment, indent=2) + "\n")


def main():
    try:
        document_checks()
        environment_checks()
    except (OSError, KeyError, ValueError, subprocess.TimeoutExpired) as error:
        check("verification_error", False, str(error))
    report = {
        "phase": "00", "checked_at_utc": datetime.now(timezone.utc).isoformat(),
        "passed": bool(CHECKS) and all(item["passed"] for item in CHECKS),
        "checks": CHECKS, "phase_01_started": False, "application_implemented": False,
        "live_provider_or_payment_tests_performed": False,
        "command": "python3 scripts/verify_phase00.py"
    }
    (RECORDS / "verification.json").write_text(json.dumps(report, indent=2) + "\n")
    for item in CHECKS:
        print(("PASS" if item["passed"] else "FAIL") + " " + item["name"])
        if not item["passed"]:
            print(json.dumps(item["detail"]))
    print(f"{sum(item['passed'] for item in CHECKS)}/{len(CHECKS)} checks passed. Phase 01 has not started.")
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
