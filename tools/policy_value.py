#!/usr/bin/env python3
import re, sys
path, dotted, default = sys.argv[1:4]
keys = dotted.split(".")
stack = []
try:
    for raw in open(path, encoding="utf-8"):
        if not raw.strip() or raw.lstrip().startswith("#"):
            continue
        indent = len(raw) - len(raw.lstrip())
        match = re.match(r"\s*([^:#]+):\s*(.*?)\s*$", raw)
        if not match:
            continue
        key, value = match.groups()
        while stack and stack[-1][0] >= indent:
            stack.pop()
        stack.append((indent, key.strip()))
        if [item[1] for item in stack] == keys and value:
            print(value.strip("'\""))
            raise SystemExit
except OSError:
    pass
print(default)
