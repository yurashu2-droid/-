#!/usr/bin/env python3
"""Reject empty or source-only archives pretending to be an IPA, and check the alarm content is inside."""
from pathlib import Path
import plistlib, sys, zipfile

if len(sys.argv) != 2:
    raise SystemExit("Usage: python3 Tools/verify_ipa.py path/to/app.ipa")
with zipfile.ZipFile(Path(sys.argv[1])) as z:
    names = set(z.namelist())
    app = "Payload/MEZAME.app/"
    plist = plistlib.loads(z.read(app + "Info.plist"))
    data = z.read(app + plist["CFBundleExecutable"])
    assert len(data) > 4096, "Executable is empty or implausibly small"
    assert data[:4] in [b"\xcf\xfa\xed\xfe", b"\xfe\xed\xfa\xcf", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca"], "Not a Mach-O executable"
    required = ["scenarios.json"] + [f"{s}_{k}" for s in ("dark", "isekai", "hero") for k in ("drama.m4a", "alarm.wav")]
    required += [f"{s}_{r}.m4a" for s in ("dark", "isekai", "hero") for r in range(4)]
    missing = [r for r in required if app + r not in names]
    assert not missing, f"Missing content: {missing}"
    assert not any("/_CodeSignature/" in n for n in names), "Unexpected code signature"
    assert z.testzip() is None, "Corrupt ZIP entry"
    print("IPA layout, Mach-O header, alarm content and ZIP integrity: PASS")
