"""The captured Claude Code session (turn<n>.jsonl from `claude -p
--output-format stream-json`) as demo/v5/session.json: one list of events
per turn (prompt, Claude's messages, tool calls and results, the answer),
with this machine's paths made relative to the project, so the take can be
rebuilt anywhere.

    python demo/v5/session.py <capture-folder> <project-folder> [demo/v5/session.json]
"""
import getpass
import json
import pathlib
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
cap, project = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
out = pathlib.Path(sys.argv[3] if len(sys.argv) > 3 else pathlib.Path(__file__).with_name("session.json"))
prompts = json.loads((cap / "prompts.json").read_text(encoding="utf-8"))

roots = sorted({str(project), str(project).replace("\\", "/"), str(project).replace("/", "\\"),
                str(project).replace("\\", "\\\\")}, key=len, reverse=True)
plugin = re.compile(r"[A-Za-z]:[\/]+Users[\/]+[^\/\"']+[\/]+\.claude[\/]+plugins[\/]+cache[\/]+\S*?(references|SKILL)")
home = re.compile(r"[A-Za-z]:[\/]+Users[\/]+[^\/\s\"']+")


def clean(x):
    if isinstance(x, str):
        for r in roots:
            x = x.replace(r + "\\", "").replace(r + "/", "").replace(r, ".")
        x = re.sub(r'cd "?\."? && ', "", x)
        x = plugin.sub(r"<plugin>/\1", x)
        x = home.sub("~", x)
        return re.sub(rf"{re.escape(getpass.getuser())}", "user", x)
    if isinstance(x, list):
        return [clean(v) for v in x]
    if isinstance(x, dict):
        return {k: clean(v) for k, v in x.items()}
    return x


turns = []
for n in range(1, len(prompts) + 1):
    events = [{"kind": "prompt", "text": prompts[n - 1]}]
    for line in open(cap / f"turn{n}.jsonl", encoding="utf8"):
        d = json.loads(line)
        if d.get("type") == "assistant":
            for c in d["message"]["content"]:
                if c["type"] == "text" and c["text"].strip():
                    events.append({"kind": "say", "text": c["text"]})
                elif c["type"] == "tool_use":
                    events.append({"kind": "tool", "name": c["name"], "input": c["input"], "id": c["id"]})
        elif d.get("type") == "user" and isinstance(d["message"]["content"], list):
            for c in d["message"]["content"]:
                if c.get("type") == "tool_result":
                    body = c["content"] if isinstance(c["content"], str) else "".join(x.get("text", "") for x in c["content"])
                    events.append({"kind": "result", "id": c["tool_use_id"], "text": body[:3000]})
        elif d.get("type") == "result":
            events.append({"kind": "answer", "text": d.get("result", ""), "seconds": round(d.get("duration_ms", 0) / 1000)})
    turns.append(clean(events))
text = json.dumps(turns, ensure_ascii=False, indent=1)
out.write_text(re.sub(rf"{re.escape(getpass.getuser())}", "user", text), encoding="utf-8")
left = [m.group(0) for m in home.finditer(out.read_text(encoding="utf-8"))]
print(out, len(turns), "turns;", "paths left:", sorted(set(left))[:5])
