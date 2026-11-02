"""Generate every spoken line in Content/script.json with the shared CapCut TTS tool.

Output: Content/voice/<key>.mp3 (skips files that already exist).
Crowd lines are rendered once per voice in CROWD and layered later by make_audio.py.
"""
import json, os, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TTS = Path(os.environ["USERPROFILE"]) / "Tools" / "capcut-tts" / "tts.cmd"
OUT = ROOT / "Content" / "voice"
CROWD = ["頼れる兄貴", "落ち着いた叔父", "荒々しい男", "爽やかな少年", "爽やかメンズ"]


def line_jobs(script):
    """Yield (key, voice_name, text, rate) for every line, keys shared with make_audio.py."""
    voices = script["voices"]
    for sc in script["scenarios"]:
        groups = [("cue", sc["cues"])] + [(e["id"], e["lines"]) for e in sc["endings"]]
        for tag, lines in groups:
            for i, ln in enumerate(lines):
                base = f"{sc['id']}_{tag}_{i:02d}" if tag == "cue" else f"{tag}_{i:02d}"
                rate = ln.get("rate", 1.0)
                if ln["voice"] == "crowd":
                    for j, v in enumerate(CROWD):
                        yield f"{base}_c{j}", v, ln["text"], rate
                else:
                    yield base, voices[ln["voice"]], ln["text"], rate


def main():
    script = json.loads((ROOT / "Content" / "script.json").read_text(encoding="utf-8"))
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = list(line_jobs(script))
    failed = []
    for n, (key, voice, text, rate) in enumerate(jobs, 1):
        dst = OUT / f"{key}.mp3"
        if dst.exists() and dst.stat().st_size > 2000:
            continue
        with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".txt", delete=False, dir=OUT) as f:
            f.write(text)
            tmp = f.name
        cmd = [str(TTS), "speak", "--text-file", tmp, "--voice", voice, "--rate", str(rate), "-o", str(dst), "--force"]
        r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
        os.unlink(tmp)
        ok = dst.exists() and dst.stat().st_size > 2000
        print(f"[{n}/{len(jobs)}] {'OK ' if ok else 'NG '} {key} ({voice})", flush=True)
        if not ok:
            failed.append(key)
            print(r.stdout[-400:], r.stderr[-400:], flush=True)
    print("failed:", failed)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
