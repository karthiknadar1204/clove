#!/usr/bin/env python3
"""Observe an already running Morrow app without opening, signing, or changing it."""

import argparse
import datetime as dt
import json
import math
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import time


def utc_now():
    return dt.datetime.now(dt.timezone.utc).isoformat()


def cpu_seconds(value):
    days, clock = value.split("-", 1) if "-" in value else ("0", value)
    parts = [float(part) for part in clock.split(":")]
    if len(parts) not in (2, 3) or any(not math.isfinite(part) or part < 0 for part in parts):
        raise ValueError("unrecognized process CPU time")
    seconds = parts[-1] + parts[-2] * 60
    if len(parts) == 3:
        seconds += parts[0] * 3600
    return int(days) * 86400 + seconds


def process_sample(pid, name):
    before = time.monotonic()
    try:
        os.kill(pid, 0)
    except (ProcessLookupError, PermissionError) as error:
        raise RuntimeError("target process unavailable") from error
    result = subprocess.run(
        ["/bin/ps", "-p", str(pid), "-o", "pid=,lstart=,time=,rss=,state=,comm="],
        capture_output=True, text=True, timeout=3, env={**os.environ, "LC_ALL": "C"},
    )
    after = time.monotonic()
    if result.returncode != 0:
        raise RuntimeError("ps did not return a target process")
    fields = result.stdout.strip().split(None, 9)
    if len(fields) != 10 or fields[0] != str(pid):
        raise RuntimeError("ps returned an unrecognized process row")
    executable = fields[9]
    if Path(executable).name != name or fields[8].startswith("Z"):
        raise RuntimeError("target identity changed or became a zombie")
    return {
        "at": utc_now(),
        "monotonic": (before + after) / 2,
        "cpu_seconds": cpu_seconds(fields[6]),
        "rss_bytes": int(fields[7]) * 1024,
        "alive": True,
        "capture_seconds": round(after - before, 6),
        "identity": (fields[0], " ".join(fields[1:6]), executable),
        "bundled_app": "/Contents/MacOS/" in executable,
    }


class WakeupObservation:
    def __init__(self, pid, duration, interval, enabled):
        self.process = None
        self.pid = pid
        self.interval = interval
        self.result = {"status": "unavailable", "source": "top -c d -stats pid,idlew"}
        if not enabled:
            self.result["reason"] = "Optional wakeup sampling was disabled."
            return
        executable = shutil.which("top")
        if not executable:
            self.result["reason"] = "top is unavailable."
            return
        count = math.ceil(duration / interval) + 1
        try:
            self.process = subprocess.Popen(
                [executable, "-l", str(count), "-s", str(interval), "-pid", str(pid), "-c", "d", "-stats", "pid,idlew"],
                stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                env={**os.environ, "LC_ALL": "C"},
            )
        except OSError:
            self.result["reason"] = "top could not be started."

    def finish(self):
        if self.process is None:
            return self.result
        try:
            stdout, _ = self.process.communicate(timeout=self.interval + 5)
        except subprocess.TimeoutExpired:
            self.process.terminate()
            try:
                self.process.communicate(timeout=3)
            except subprocess.TimeoutExpired:
                self.process.kill()
                self.process.communicate()
            self.result["reason"] = "top did not finish within its bounded sample window."
            return self.result
        if self.process.returncode != 0:
            self.result.update(reason="top does not expose an accessible idle-wakeup counter on this Mac.",
                               exit_code=self.process.returncode)
            return self.result
        if len(stdout) > 131072 or not re.search(r"\bIDLEW\b", stdout, re.IGNORECASE):
            self.result["reason"] = "top output did not identify an idle-wakeup counter."
            return self.result
        rows = re.findall(rf"^\s*{self.pid}\s+(\d+)\s*$", stdout, re.MULTILINE)
        deltas = [int(value) for value in rows[1:]]
        if not deltas:
            self.result["reason"] = "top returned no target wakeup deltas after its initial sample."
            return self.result
        self.result.update(status="observed", delta_counts=deltas[:64], nominal_interval_seconds=self.interval,
                           total_observed_deltas=sum(deltas),
                           caveat="Initial sample discarded; top delta windows are separate from the ps CPU boundaries.")
        return self.result


def parse_args():
    parser = argparse.ArgumentParser(
        description="Measure one warm idle observation of a normally launched Morrow.app (30–60 seconds). "
                    "CPU uses elapsed process CPU-time difference; ps lifetime CPU percentages are never used. "
                    "This tool neither launches nor interacts with the app. No sudo or passwords are requested.",
        epilog="Example: python3 scripts/measure_phase09_idle.py --pid 12345 --duration 45 "
               "--configuration Debug --workload 'Popover closed; one upcoming test event; reminders enabled' "
               "--output build/phase09-idle.json. Use generic workload text without calendar titles or private data. "
               "Keep the workload and foreground apps steady. A single run supports an observation, not a battery claim.",
    )
    parser.add_argument("--pid", type=int, required=True, help="PID of the existing Morrow.app process")
    parser.add_argument("--process-name", default="Morrow", help="Expected executable basename (default: Morrow)")
    parser.add_argument("--duration", type=int, default=45, choices=range(30, 61), metavar="30..60")
    parser.add_argument("--interval", type=int, default=5, choices=range(1, 6), metavar="1..5")
    parser.add_argument("--warmup", type=int, default=10, choices=range(0, 121), metavar="0..120",
                        help="Warmup before the measured window, with process identity checks (default: 10 seconds)")
    parser.add_argument("--configuration", choices=["Debug", "Release", "Unknown"], default="Unknown")
    parser.add_argument("--workload", required=True, help="Generic workload and feature settings; no private content")
    parser.add_argument("--skip-wakeups", action="store_true", help="Skip optional read-only top wakeup-counter sampling")
    parser.add_argument("--output", type=Path, help="Optional JSON artifact path; bounded JSON is also written to stdout")
    args = parser.parse_args()
    if args.pid <= 0 or len(args.workload) > 512 or not args.process_name or len(args.process_name) > 64:
        parser.error("Use a positive PID, a process name up to 64 characters, and a workload up to 512 characters.")
    return args


def main():
    args = parse_args()
    report = {
        "schema": "morrow-phase09-idle-v1", "started_at": utc_now(), "success": False,
        "claim": "Single-run warm idle process observation under the declared workload.",
        "workload": args.workload, "configuration": args.configuration, "run_count": 1,
        "target": {"pid": args.pid, "executable_name": args.process_name},
        "host": {"system": platform.system(), "macos": platform.mac_ver()[0],
                 "logical_cpu_count": os.cpu_count(), "load_average_start": list(os.getloadavg())},
        "requested_duration_seconds": args.duration, "interval_seconds": args.interval,
        "warmup_seconds": args.warmup, "samples": [], "failures": [],
        "limitations": ["No comparison, battery-life conclusion, or causal bottleneck diagnosis is made.",
                        "CPU comes from process CPU-time deltas; RSS is resident memory, not physical footprint.",
                        "Other apps, debug instrumentation, provider refreshes, and measurement tools can affect this observation.",
                        "Feature success and provider refresh counts must be checked with the separate acceptance evidence."],
        "powermetrics": {"available": shutil.which("powermetrics") is not None, "used": False,
                         "reason": "Privileged power sampling is excluded; no sudo or password interaction."},
    }
    observer = None
    measured = []
    identity = None
    phase = "warmup"
    try:
        if platform.system() != "Darwin":
            raise RuntimeError("This observation requires macOS.")
        warm_until = time.monotonic() + args.warmup
        warm_checks = 0
        while True:
            sample = process_sample(args.pid, args.process_name)
            identity = identity or sample["identity"]
            if sample["identity"] != identity:
                raise RuntimeError("Target PID was reused or the process identity changed.")
            warm_checks += 1
            remaining = warm_until - time.monotonic()
            if remaining <= 0:
                break
            time.sleep(min(args.interval, remaining))
        report["warmup_alive_checks"] = warm_checks
        report["target"].update(bundled_app=sample["bundled_app"], started_at=identity[1])
        if not sample["bundled_app"]:
            raise RuntimeError("Target is not a normally launched app-bundle executable.")
        phase = "measurement"
        observer = WakeupObservation(args.pid, args.duration, args.interval, not args.skip_wakeups)
        report["measurement_started_at"] = utc_now()
        first = process_sample(args.pid, args.process_name)
        measured.append(first)
        deadline = first["monotonic"] + args.duration
        next_sample = first["monotonic"] + args.interval
        while measured[-1]["monotonic"] < deadline:
            time.sleep(max(0, min(next_sample, deadline) - time.monotonic()))
            sample = process_sample(args.pid, args.process_name)
            if sample["identity"] != identity:
                raise RuntimeError("Target PID was reused or the process identity changed.")
            measured.append(sample)
            if len(measured) > 64:
                raise RuntimeError("Sample bound exceeded.")
            next_sample += args.interval
        elapsed = measured[-1]["monotonic"] - first["monotonic"]
        cpu = measured[-1]["cpu_seconds"] - first["cpu_seconds"]
        if elapsed <= 0 or cpu < 0:
            raise RuntimeError("Process counters were discontinuous.")
        percent = cpu / elapsed * 100
        if percent > (os.cpu_count() or 1) * 100 + 1:
            raise RuntimeError("CPU delta exceeds the host's logical CPU capacity.")
        rss = [sample["rss_bytes"] for sample in measured]
        report.update(success=True, elapsed_seconds=round(elapsed, 6), process_cpu_seconds=round(cpu, 6),
                      cpu_percent_one_logical_core=round(percent, 4),
                      cpu_resolution_floor_percent=round(0.01 / elapsed * 100, 4),
                      rss_bytes={"first": rss[0], "last": rss[-1], "minimum": min(rss), "maximum": max(rss)})
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        report["failures"].append({"phase": phase, "at": utc_now(), "reason": str(error)[:256]})
    except KeyboardInterrupt:
        report["failures"].append({"phase": phase, "at": utc_now(), "reason": "Observation interrupted."})
    finally:
        report["measurement_ended_at"] = utc_now()
        report["wakeups"] = observer.finish() if observer else {"status": "unavailable", "reason": "Measurement did not start."}
    if measured:
        first_time = measured[0]["monotonic"]
        for sample in measured[:64]:
            report["samples"].append({key: value for key, value in sample.items() if key not in ("identity", "monotonic", "bundled_app")}
                                    | {"elapsed_seconds": round(sample["monotonic"] - first_time, 6)})
    report["failure_count"] = len(report["failures"])
    report["host"]["load_average_end"] = list(os.getloadavg())
    report["ended_at"] = utc_now()
    encoded = json.dumps(report, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(encoded)
    print(encoded, end="")
    return 0 if report["success"] else 2


if __name__ == "__main__":
    raise SystemExit(main())
