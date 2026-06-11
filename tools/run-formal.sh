#!/usr/bin/env bash
set -uo pipefail
. "$(dirname "$0")/common.sh"
FILE=quality/formal_targets.yaml
if [[ ! -f "$FILE" ]] || ! grep -Eq '^[[:space:]]*-[[:space:]]+(name|type|command):' "$FILE"; then
  echo "No formal targets configured"; record formal not_configured; exit 0
fi
mkdir -p "$REPORT_DIR/formal"
python3 - "$FILE" "$REPORT_DIR/formal" <<'PY'
import pathlib, subprocess, sys
src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
commands=[]; name=None
for line in src.read_text().splitlines():
    s=line.strip()
    if s.startswith("- name:"): name=s.split(":",1)[1].strip()
    elif s.startswith("command:"): commands.append((name or f"target-{len(commands)+1}",s.split(":",1)[1].strip().strip("'\"")))
failed=0
for name, command in commands:
    p=subprocess.run(command,shell=True,text=True,capture_output=True)
    (out/(name.replace("/","_")+".log")).write_text(p.stdout+p.stderr)
    failed += p.returncode != 0
print(f"{len(commands)-failed}/{len(commands)} formal targets passed")
raise SystemExit(bool(failed))
PY
rc=$?; record formal "$([[ $rc == 0 ]] && echo pass || echo fail)"; exit "$rc"
