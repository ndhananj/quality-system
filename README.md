# Quality System

A single Linux repository that installs quality tools and exposes global GNU Make targets through `MAKEFILES`. No project wrapper or separate `quality` command is required. Reports are written to the current project's `quality/reports/`.

## Installation

```sh
git clone <repo-url> ~/src/quality-system
cd ~/src/quality-system
./install.sh
source ~/.bashrc
make quality-doctor
```

`install.sh` supports Ubuntu, Linux Mint, and Debian most directly. It installs system packages with apt, user tools under `~/.local`, and adds these directories and the repository's `quality.mk` to `~/.bashrc`. Docker group changes may require logout/login.

## Usage

From any Git repository:

```sh
cd ~/src/some-project
make quality
make quality-init
make quality-secrets
make quality-python
make quality-js
make quality-java
make quality-cpp
make quality-loc
make quality-duplication
make quality-coupling
make quality-formal
make quality-report
```

Other targets are `make quality-doctor`, `make quality-install-tools`, `make quality-sonarqube-up`, and `make quality-sonarqube`.

`make quality-init` copies policy, allowlist, scanner, and language templates without overwriting files. Existing paths receive a `.new` version. Projects need no initialization before `make quality` can run.

## Design

- One repository supplies global make targets and tool installation.
- GNU Make loads `quality.mk` through the global `MAKEFILES` environment variable.
- Target scripts resolve from this repository; checks run against the caller's current directory.
- Existing violations may be recorded in `quality/baselines/`; new regressions are gated.
- Optional or unavailable metrics are reported as `unknown`, not fabricated.

## Metrics

The system covers cyclomatic and cognitive complexity, duplication, hard-coded secrets and config, maintainability index, Halstead metrics, coupling, cohesion, dependency cycles, forbidden dependencies, LOC and function/file size, test status, coverage, configured formal verification, and an optional SonarQube dashboard.

SonarQube is the broad dashboard for complexity, duplication, maintainability, security hotspots, and code smells. Start its localhost-only Community/Postgres stack with `make quality-sonarqube-up`, then add `sonar-project.properties` based on the generated example.

## Security

- Gitleaks detects credentials in the repository.
- TruffleHog scans Git history and identifies verified findings.
- detect-secrets supports project baselines.
- Bandit finds Python security problems and hardcoded passwords.
- Semgrep applies project or built-in hardcoding rules.

History findings require review, revocation, and rotation. History is never rewritten automatically.

## Quality Philosophy

Code quality must be measured. New code should meet stricter gates than legacy code, and existing problems may be baselined while new regressions fail. LOC is a liability and cost measure, never a productivity measure.

Formal verification is selective. Configure it for critical algorithms, protocols, safety invariants, state machines, and security-sensitive logic. Do not impose it as a blanket requirement on every file.

## Uninstall

```sh
./uninstall.sh
source ~/.bashrc
```

This removes only the `MAKEFILES` entry for this repository. Shared tools remain installed.
