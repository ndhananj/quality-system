#!/usr/bin/env bash
set -euo pipefail
if command -v sonar-scanner >/dev/null 2>&1 && [[ -f sonar-project.properties ]]; then
  sonar-scanner
else
  echo "SonarQube is optional. Start local SonarQube: make quality-sonarqube-up"
  echo "Add sonar-project.properties (see the quality-init example)."
fi
