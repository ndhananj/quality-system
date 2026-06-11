QUALITY_SYSTEM_ROOT := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))

.PHONY: quality quality-doctor quality-install-tools quality-init quality-secrets quality-python quality-js quality-java quality-cpp quality-loc quality-duplication quality-coupling quality-formal quality-sonarqube-up quality-sonarqube quality-report

quality:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-quality.sh
quality-doctor:
	@$(QUALITY_SYSTEM_ROOT)/tools/doctor.sh
quality-install-tools:
	@$(QUALITY_SYSTEM_ROOT)/tools/install-tools-ubuntu.sh
quality-init:
	@$(QUALITY_SYSTEM_ROOT)/tools/init-project.sh
quality-secrets:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-secrets.sh
quality-python:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-python.sh
quality-js:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-js.sh
quality-java:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-java.sh
quality-cpp:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-cpp.sh
quality-loc:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-loc.sh
quality-duplication:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-duplication.sh
quality-coupling:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-coupling.sh
quality-formal:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-formal.sh
quality-sonarqube-up:
	@docker compose -f $(QUALITY_SYSTEM_ROOT)/docker/sonarqube/docker-compose.yml up -d
quality-sonarqube:
	@$(QUALITY_SYSTEM_ROOT)/tools/run-sonarqube.sh
quality-report:
	@cat quality/reports/quality_summary.json 2>/dev/null || echo "No quality report found."
