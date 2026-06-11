#!/usr/bin/env python3
import argparse, json, pathlib, re, xml.etree.ElementTree as ET

p=argparse.ArgumentParser()
p.add_argument("--reports", default="quality/reports")
p.add_argument("--policy", required=True)
a=p.parse_args(); r=pathlib.Path(a.reports)

def policy(path, default):
    keys=path.split("."); stack=[]
    try:
        for raw in pathlib.Path(a.policy).read_text().splitlines():
            if not raw.strip() or raw.lstrip().startswith("#"): continue
            indent=len(raw)-len(raw.lstrip()); m=re.match(r"\s*([^:#]+):\s*(.*?)\s*$",raw)
            if not m: continue
            while stack and stack[-1][0]>=indent: stack.pop()
            stack.append((indent,m.group(1).strip()))
            if [x[1] for x in stack]==keys and m.group(2): return m.group(2).strip("'\"")
    except OSError: pass
    return default
def load(name, default=None):
    try: return json.loads((r/name).read_text())
    except Exception: return default
def state(name, default="unknown"):
    try: return (r/f"status-{name}").read_text().strip()
    except OSError: return default

ccmax=None
for entries in (load("radon-cc.json",{}) or {}).values():
    for item in entries:
        value=item.get("complexity")
        ccmax=value if ccmax is None else max(ccmax,value)
maint=None
grades=[]
for value in (load("radon-maintainability.json",{}) or {}).values():
    if isinstance(value,dict) and value.get("rank"): grades.append(value["rank"])
if grades: maint=max(grades)
dup=(load("jscpd.json",{}) or {}).get("statistics",{}).get("total",{}).get("percentage")
cloc=load("cloc.json",{}) or {}; total=(cloc.get("SUM") or {}).get("code")
largest_function=None
for name in ("lizard.xml","lizard-cpp.xml"):
    try:
        root=ET.parse(r/name).getroot()
        values=[int(x.get("value")) for x in root.iter() if x.get("type") in ("nloc","length") and (x.get("value") or "").isdigit()]
        if values: largest_function=max([largest_function or 0]+values)
    except Exception: pass
gitleaks=load("gitleaks.json",[]) or []
truffle_lines=[x for x in (r/"trufflehog.json").read_text().splitlines() if x.strip()] if (r/"trufflehog.json").exists() else []
verified=0
for line in truffle_lines:
    try: verified += bool(json.loads(line).get("Verified"))
    except Exception: pass
new_secrets=len(gitleaks)+len(truffle_lines)
hardcoding=len((load("semgrep-hardcoding.json",{}) or {}).get("results",[]))
types=(r/"project-types.txt").read_text().split() if (r/"project-types.txt").exists() else []
failed=[x.name[7:] for x in r.glob("status-*") if x.read_text().strip()=="fail"]
formal=state("formal","not_configured")
summary={
 "status":"fail" if failed else "pass","project_types":types,
 "metrics":{
  "cyclomatic_complexity":{"max":ccmax,"threshold":int(policy("cyclomatic_complexity.excellent_max_per_function","10")),"status":"unknown" if ccmax is None else ("pass" if ccmax<=int(policy("cyclomatic_complexity.fail_new_code_over","15")) else "fail")},
  "cognitive_complexity":{"max":None,"threshold":int(policy("cognitive_complexity.excellent_max_per_function","15")),"status":"unknown"},
  "duplication_percent":{"value":dup,"threshold":float(policy("duplication.excellent_max_percent","3")),"status":"unknown" if dup is None else ("pass" if dup<=float(policy("duplication.fail_new_code_percent_over","5")) else "fail")},
  "maintainability":{"worst_grade":maint,"threshold":policy("maintainability.radon_min_grade","B"),"status":"unknown" if maint is None else ("pass" if maint<=policy("maintainability.fail_grade_below","C") else "fail")},
  "halstead":{"tracked":(r/"radon-halstead.json").exists(),"status":"pass" if (r/"radon-halstead.json").exists() else "unknown"},
  "coupling":{"cycles":None,"forbidden_dependencies":None,"status":state("coupling")},
  "cohesion":{"tracked":(r/"cohesion.txt").exists() or (r/"coupling-cohesion.txt").exists(),"status":"unknown"},
  "loc":{"total":total,"largest_file":None,"largest_function":largest_function,"status":state("loc")},
  "secrets":{"verified_live":verified,"new_findings":new_secrets,"status":state("secrets")},
  "hardcoding":{"new_unapproved_literals":hardcoding,"status":"fail" if hardcoding else "pass"},
  "formal_verification":{"configured_targets":0 if formal=="not_configured" else 1,"passed_targets":1 if formal=="pass" else 0,"failed_targets":1 if formal=="fail" else 0,"status":formal},
  "tests":{"ran":state("tests") in ("pass","fail"),"status":state("tests","not_found")}
 },"failed_checks":failed,"warnings":[]
}
for key,value in summary["metrics"].items():
    if isinstance(value,dict) and value.get("status")=="fail" and key not in summary["failed_checks"]: summary["failed_checks"].append(key)
summary["status"]="fail" if summary["failed_checks"] else "pass"
(r/"quality_summary.json").write_text(json.dumps(summary,indent=2)+"\n")
print(f"quality: {summary['status']} ({len(summary['failed_checks'])} failed)")
