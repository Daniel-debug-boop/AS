# Shortcuts for the checks in this repo. `make` alone lists them.
# They all call ./check.sh so there is exactly one implementation.

.PHONY: help check manifests tests brief sidecars links attributions room cluster clean

help:
	@sed -n '2,6p' $(firstword $(MAKEFILE_LIST)) | sed 's/^# \{0,1\}//'
	@echo
	@echo "  make check                 every check"
	@echo "  make manifests             schema + invariants + budgets"
	@echo "  make tests                 regression/unit tests"
	@echo "  make brief                 validate docs/project-brief.json at G0"
	@echo "  make sidecars              validate provenance sidecars in assets/"
	@echo "  make links                 every URL resolves"
	@echo "  make attributions          ATTRIBUTIONS.md from sidecars"
	@echo "  make room GLB=rooms/a.glb  one room against the per-room budget"
	@echo "  make cluster GLBS='street.glb rooms/*.glb'  aggregate frame budget"

check:
	@./check.sh all

manifests:
	@./check.sh manifests

tests:
	@./check.sh tests

brief:
	@./check.sh brief

sidecars:
	@./check.sh sidecars

links:
	@./check.sh links

attributions:
	@./check.sh attributions

room:
	@test -n "$(GLB)" || { echo "usage: make room GLB=path/to/room_l0.glb"; exit 2; }
	@./check.sh room "$(GLB)"

cluster:
	@test -n "$(GLBS)" || { echo "usage: make cluster GLBS='street.glb rooms/*.glb'"; exit 2; }
	@./check.sh cluster $(GLBS)
