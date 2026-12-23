# Basecamp SDK Makefile
#
# Orchestrates both Smithy spec and Go SDK

.PHONY: all check clean help setup tools provenance-sync provenance-check sync-status bump sync-spec-version sync-spec-version-check sync-api-version sync-api-version-check doc-constants-check release

# Default: run all checks
all: check

#------------------------------------------------------------------------------
# Smithy targets
#------------------------------------------------------------------------------

.PHONY: smithy-validate smithy-build smithy-check smithy-clean smithy-mapper smithy-mapper-test behavior-model behavior-model-check

# Validate Smithy spec
smithy-validate: smithy-mapper
	@echo "==> Validating Smithy spec..."
	cd spec && smithy validate

# Build the custom Smithy OpenAPI mapper
smithy-mapper:
	@echo "==> Building Smithy OpenAPI mapper..."
	cd spec/smithy-bare-arrays && ./gradlew publishToMavenLocal --quiet

# Unit-test the custom Smithy OpenAPI mappers.
#
# Wired into `make check` on purpose. The mappers own the difference between
# what Smithy's protocol forces (wrapped outputs) and what BC3 actually sends
# (bare bodies), and their tests were unrunnable for long enough that three of
# them had drifted out of agreement with the code: `./gradlew test` here could
# not even resolve JUnit, so nothing reported it.
#
# ORDER-ONLY EDGE: `| smithy-mapper` (#674).
#
# This is the anchor comment for the three `| ` edges added for that issue. The
# other two — on kt-test and conformance-kotlin — say "see smithy-mapper-test".
#
# Two Gradle invocations in one project directory are not a supported
# configuration: they share <project>/.gradle (the file-hash and task-history
# caches, i.e. the FilePageCache) and they write the same task output
# directories. Gradle's cross-process locks serialize the caches; nothing
# serializes the outputs. `check-targets` lists five Gradle-backed targets as
# INDEPENDENT prerequisites, so `make -j` is free to schedule any two of them at
# once — including this one against smithy-mapper, a second same-directory pair
# beyond the Kotlin trio #674 describes.
#
# Order-only rather than a normal prerequisite because it is a mutex, not a
# dependency: `./gradlew test` already builds main, so nothing here needs the
# published jar. Order-only over a per-target GRADLE_USER_HOME because
# GRADLE_USER_HOME isolates ~/.gradle and leaves <project>/.gradle and
# <project>/build — where the collision actually is — shared; it would also cost
# a second cold cache, and this repo already runs concurrent Gradle across ~30
# worktrees against one ~/.gradle without trouble.
#
# The cost of an order-only edge on a .PHONY target is that it RUNS: `make
# smithy-mapper-test` now publishes the jar first (~3s, and up-to-date on the
# second run). Direction chosen accordingly — see the Kotlin edges, where it
# decides which target absorbs the collateral.
#
# scripts/check-gradle-serialization.rb enforces that these edges exist and that
# every Gradle target reachable from check-targets is totally ordered.
smithy-mapper-test: | smithy-mapper
	@echo "==> Testing Smithy OpenAPI mappers..."
	cd spec/smithy-bare-arrays && ./gradlew test --quiet

# Build OpenAPI from Smithy (also regenerates behavior model + syncs API version)
smithy-build: behavior-model smithy-mapper
	@$(MAKE) sync-spec-version
	@echo "==> Building OpenAPI from Smithy..."
	cd spec && smithy build
	cp spec/build/smithy/openapi/openapi/Basecamp.openapi.json openapi.json
	@echo "==> Post-processing OpenAPI for Go types..."
	./scripts/enhance-openapi-go-types.sh
	@echo "Updated openapi.json"
	@$(MAKE) sync-api-version

# Check that openapi.json is up to date
smithy-check: smithy-validate smithy-mapper
	@$(MAKE) sync-spec-version-check
	@echo "==> Checking OpenAPI freshness..."
	@cd spec && smithy build
	@TMPFILE=$$(mktemp) && \
		cp spec/build/smithy/openapi/openapi/Basecamp.openapi.json "$$TMPFILE" && \
		./scripts/enhance-openapi-go-types.sh "$$TMPFILE" "$$TMPFILE" > /dev/null 2>&1 && \
		(diff -q openapi.json "$$TMPFILE" > /dev/null 2>&1 || \
			(rm -f "$$TMPFILE" && echo "ERROR: openapi.json is out of date. Run 'make smithy-build'" && exit 1)) && \
		rm -f "$$TMPFILE"
	@echo "openapi.json is up to date"

# Clean Smithy build artifacts
smithy-clean:
	rm -rf spec/build spec/smithy-bare-arrays/build spec/smithy-bare-arrays/.gradle

# Generate behavior model from Smithy spec
behavior-model: smithy-mapper
	@echo "==> Generating behavior model..."
	@cd spec && smithy build
	./scripts/generate-behavior-model
	@echo "Updated behavior-model.json"

# Check that behavior-model.json is up to date
behavior-model-check:
	@echo "==> Checking behavior model freshness..."
	@./scripts/generate-behavior-model spec/build/smithy/source/model/model.json behavior-model.json.tmp
	@diff -q behavior-model.json behavior-model.json.tmp > /dev/null 2>&1 || \
		(rm -f behavior-model.json.tmp && echo "ERROR: behavior-model.json is out of date. Run 'make behavior-model'" && exit 1)
	@rm -f behavior-model.json.tmp
	@echo "behavior-model.json is up to date"

.PHONY: url-routes url-routes-check

# Generate url-routes.json from OpenAPI spec
url-routes:
	@echo "==> Generating URL routes..."
	./scripts/generate-url-routes
	@echo "Updated go/pkg/basecamp/url-routes.json"

# Check that url-routes.json is up to date
url-routes-check:
	@echo "==> Checking URL routes freshness..."
	@./scripts/generate-url-routes openapi.json go/pkg/basecamp/url-routes.json.tmp
	@diff -q go/pkg/basecamp/url-routes.json go/pkg/basecamp/url-routes.json.tmp > /dev/null 2>&1 || \
		(rm -f go/pkg/basecamp/url-routes.json.tmp && echo "ERROR: url-routes.json is out of date. Run 'make url-routes'" && exit 1)
	@rm -f go/pkg/basecamp/url-routes.json.tmp
	@echo "url-routes.json is up to date"

.PHONY: resource-routes resource-routes-check test-check-resource-routes url-pairs-check

# Generate the URL resolver's route table (SPEC.md §25): spec/resource-routes.json
# and every SDK's copy of it but Swift's (Go, TypeScript, Ruby, Python, Kotlin,
# Rust), from openapi.json's x-basecamp-resource-route traits. Swift's copy is
# emitted by `make swift-generate` from spec/resource-routes.json, which
# `make generate` runs after this.
resource-routes:
	@./scripts/generate-resource-routes

# Freshness, operation and label shape, unambiguity, bc3 evidence for every path,
# and origin families (scripts/check-resource-routes.rb's header).
resource-routes-check:
	@echo "==> Checking resource routes..."
	@ruby ./scripts/check-resource-routes.rb

# Drive that gate from outside: each case breaks one invariant on a copy of the
# inputs and asserts the gate names it.
test-check-resource-routes:
	@ruby ./scripts/test-check-resource-routes.rb

# The Kotlin and Swift reference pages (kotlin/REFERENCE.md, swift/REFERENCE.md):
# every public method, model and field, read from the SDK sources. No Kotlin or
# Swift toolchain needed.
.PHONY: mobile-reference mobile-reference-check
mobile-reference:
	@ruby ./scripts/generate-mobile-reference

mobile-reference-check:
	@echo "==> Checking the Kotlin and Swift reference pages..."
	@ruby ./scripts/generate-mobile-reference --check

# Every url/app_url shape in bc3's API documentation has a resolver vector.
# Needs BC3_REPO_PATH, so it is NOT in `make check`: run it when you repin,
# beside bc3-routes-check.
url-pairs-check:
	@./scripts/extract-url-pairs

.PHONY: catalog catalog-check

# Generate go/pkg/basecamp/catalog/catalog.json — the distilled, embedded tool
# Catalog. Joins openapi.json (identity, wire shape, body schemas) with
# behavior-model.json (per-operation traits) into one self-contained artifact
# (request-body $refs inlined) that downstream catalog consumers read straight
# from the pinned SDK dependency instead of vendoring and re-joining the two
# raw model files. `go run` uses the go.work module scripts/gen-catalog; the
# module is stdlib-only, so it needs no network. See that command's package
# doc for the join contract and the destructive-trait gap.
#
# The catalog states open enums as {type, enum, x-basecamp-open-enum}, so both
# targets read openapi.json through scripts/collapse-open-enums (SPEC.md §10,
# Open Enums); gen-catalog refuses the anyOf wire form.
catalog:
	@echo "==> Generating tool catalog..."
	@work=$$(mktemp -d) && trap 'rm -rf "$${work:?}"' EXIT && \
		./scripts/collapse-open-enums openapi.json "$$work/openapi.json" && \
		go run ./scripts/gen-catalog/ "$$work/openapi.json" behavior-model.json go/pkg/basecamp/catalog/catalog.json
	@echo "Updated go/pkg/basecamp/catalog/catalog.json"

# Check that catalog.json is up to date. Byte-for-byte, matching the
# url-routes/behavior-model gates: the embedded catalog is a pure function of
# the two model files, so any drift means someone changed a model without
# regenerating. First runs the generator's own unit tests, then regenerates to
# a temp file and diffs.
catalog-check:
	@echo "==> Running catalog generator tests..."
	@go test ./scripts/gen-catalog/
	@echo "==> Checking tool catalog freshness..."
	@work=$$(mktemp -d) && trap 'rm -rf "$${work:?}"' EXIT && \
		./scripts/collapse-open-enums openapi.json "$$work/openapi.json" && \
		go run ./scripts/gen-catalog/ "$$work/openapi.json" behavior-model.json go/pkg/basecamp/catalog/catalog.json.tmp
	@diff -q go/pkg/basecamp/catalog/catalog.json go/pkg/basecamp/catalog/catalog.json.tmp > /dev/null 2>&1 || \
		(rm -f go/pkg/basecamp/catalog/catalog.json.tmp && echo "ERROR: catalog.json is out of date. Run 'make catalog'" && exit 1)
	@rm -f go/pkg/basecamp/catalog/catalog.json.tmp
	@echo "catalog.json is up to date"

.PHONY: bc3-routes bc3-route-parity test-bc3-route-parity bc3-routes-check check-known-defect-issues-open test-check-known-defect-issues-open

# Regenerate spec/bc3-routes.json — the vendored table of routes bc3 actually
# serves, extracted from its API docs at the pinned provenance revision.
# Needs a bc3 checkout; reads through `git show <pin>:` so the output is a pure
# function of the pin, not of whatever bc3's working tree happens to hold.
bc3-routes:
	@echo "==> Extracting bc3 routes at the pinned revision..."
	@./scripts/generate-bc3-routes
	@echo "Updated spec/bc3-routes.json"

# Compare the SDK's declared routes against bc3's, both directions. Offline:
# reads only the vendored table, so it runs in `make check` and in every CI job
# with no bc3 checkout and no secret. A gate that skips when its input is absent
# cannot prevent anything, and skipping is how two 404ing routes shipped.
bc3-route-parity:
	@echo "==> Checking bc3 route parity..."
	@./scripts/check-bc3-route-parity

# The allowlist discharges claims by pointing at an issue number, and the gate
# above only checks that the number IS a number. #588 auto-closed while nine
# live 404s still pointed at it and that gate stayed green throughout. This
# verifies the referenced issues are still OPEN.
#
# Deliberately NOT in `check-targets` and NOT folded into the gate above: issue
# state needs the network, and that gate's whole guarantee is that it has no
# skip path. This one runs as its own CI job and fails closed.
check-known-defect-issues-open:
	@echo "==> Checking known-defect tracking issues are open..."
	@./scripts/check-known-defect-issues-open

# Drive that gate from outside. Its live run verifies whatever the allowlist
# and registry currently reference, and a green run proves only that those
# issues are open — so without this NOTHING exercises the closed-issue
# rejection, the fail-closed paths, or the second reference shape. Offline: PATH
# is stripped to a stub `gh` answering from a canned table, because a self-test
# that asked GitHub would assert against whatever is true this morning.
#
# Offline, but deliberately NOT in `check-targets` either: it belongs with the
# gate it tests, and that gate is a CI job of its own.
test-check-known-defect-issues-open:
	@ruby ./scripts/test-check-known-defect-issues-open

# Drive that gate from outside with adversarial allowlists. The live run only
# exercises the VALID file, so nothing proves `modeled_as` — the one disposition
# asserting something is DONE, and the same class of claim that shipped
# ListForwards and RepositionTodolistGroup as 404s — rejects anything. Each case
# substitutes a REAL operationId for a REAL route via BC3_ROUTE_ALLOWLIST; the
# route tables are never faked.
test-bc3-route-parity:
	@ruby ./scripts/test-check-bc3-route-parity.rb

# Freshness gate for the vendored table: regenerate at the current pin and diff.
#
# Needs BC3_REPO_PATH, so it is NOT in `make check` and NOT in CI — no workflow
# checks out bc3 today, and inventing a secret for one is a provisioning
# decision, not a code change. Run it by hand when you repin. Tracked in #589.
#
# What still holds without it: bc3-route-parity verifies the table's recorded
# revision equals the provenance pin, and verifies a SHA-256 fingerprint of this
# generator plus the normalizer, so a changed extractor with a stale table fails
# offline. What it cannot catch is a hand-edited `source.revision` that matches
# the pin without regeneration — that needs bc3, hence #589.
#
# Generates into a real temp dir rather than a sibling .tmp file: an in-tree temp
# path races under `make -j` and can miss extra files.
bc3-routes-check:
	@echo "==> Checking bc3 route table freshness..."
	@tmp=$$(mktemp -d) && trap 'rm -rf "$$tmp"' EXIT && \
		./scripts/generate-bc3-routes "$$tmp/bc3-routes.json" && \
		diff -q spec/bc3-routes.json "$$tmp/bc3-routes.json" > /dev/null 2>&1 || \
		{ echo "ERROR: spec/bc3-routes.json is out of date for the current pin. Run 'make bc3-routes'"; exit 1; }
	@echo "spec/bc3-routes.json is up to date"

#------------------------------------------------------------------------------
# API Provenance targets
#------------------------------------------------------------------------------

# Copy api-provenance.json into Go package for go:embed
provenance-sync:
	@cp spec/api-provenance.json go/pkg/basecamp/api-provenance.json

# Check that the Go embedded provenance matches the canonical spec file
provenance-check:
	@diff -q spec/api-provenance.json go/pkg/basecamp/api-provenance.json > /dev/null 2>&1 || \
		(echo "ERROR: go/pkg/basecamp/api-provenance.json is out of date. Run 'make provenance-sync'" && exit 1)
	@echo "api-provenance.json is up to date"

# Show upstream changes since last spec sync (queries GitHub via gh CLI).
BC3_REPO ?= basecamp/bc3

sync-status:
	@command -v gh > /dev/null 2>&1 || { echo "ERROR: gh CLI not found. Install: https://cli.github.com"; exit 1; }
	@command -v jq > /dev/null 2>&1 || { echo "ERROR: jq not found. Install: https://jqlang.github.io/jq/"; exit 1; }
	@gh auth status > /dev/null 2>&1 || { echo "ERROR: gh not authenticated. Run: gh auth login"; exit 1; }
	@BC3_REPO="$(BC3_REPO)" ./scripts/report-bc3-drift.sh \
		"$$(jq -r '.bc3.revision // empty' spec/api-provenance.json)" \
		"$$(jq -r '.bc3.branch // "master"' spec/api-provenance.json)" \
		"primary"
	@for COMPAT_KEY in $$(jq -r '.compatibility // {} | keys[]' spec/api-provenance.json); do \
		echo ""; \
		BC3_REPO="$(BC3_REPO)" ./scripts/report-bc3-drift.sh \
			"$$(jq -r --arg k "$$COMPAT_KEY" '.compatibility[$$k].revision // empty' spec/api-provenance.json)" \
			"$$(jq -r --arg k "$$COMPAT_KEY" '.compatibility[$$k].branch // "master"' spec/api-provenance.json)" \
			"compat"; \
	done

#------------------------------------------------------------------------------
# Version management
#------------------------------------------------------------------------------

# Bump SDK version across all languages: make bump VERSION=x.y.z
bump:
ifndef VERSION
	$(error VERSION is required. Usage: make bump VERSION=x.y.z)
endif
	@./scripts/bump-version.sh $(VERSION)

# Tag and push a global release: make release VERSION=x.y.z
release:
ifndef VERSION
	$(error VERSION is required. Usage: make release VERSION=x.y.z)
endif
	@echo "Releasing v$(VERSION)..."
	@# Verify version constants match — every file scripts/bump-version.sh writes
	@test "$$(jq -r '.version' package.json)" = "$(VERSION)" || \
		{ echo "ERROR: Root package.json version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qF 'Version = "$(VERSION)"' go/pkg/basecamp/version.go || \
		{ echo "ERROR: Go version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@test "$$(jq -r '.version' typescript/package.json)" = "$(VERSION)" || \
		{ echo "ERROR: TypeScript version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qxF 'export const VERSION = "$(VERSION)";' typescript/src/client.ts || \
		{ echo "ERROR: TypeScript client VERSION constant does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qF 'VERSION = "$(VERSION)"' ruby/lib/basecamp/version.rb || \
		{ echo "ERROR: Ruby version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qF 'const val VERSION = "$(VERSION)"' kotlin/sdk/src/commonMain/kotlin/com/basecamp/sdk/BasecampConfig.kt || \
		{ echo "ERROR: Kotlin version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qF 'version = "$(VERSION)"' kotlin/sdk/build.gradle.kts || \
		{ echo "ERROR: Kotlin Gradle project version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qF 'public static let version = "$(VERSION)"' swift/Sources/Basecamp/BasecampConfig.swift || \
		{ echo "ERROR: Swift version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@awk -v want='version = "$(VERSION)"' '/^\[/ { inproj = ($$0 == "[project]") } inproj && $$0 == want { found = 1 } END { exit !found }' python/pyproject.toml || \
		{ echo "ERROR: Python pyproject.toml [project].version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qF 'VERSION = "$(VERSION)"' python/src/basecamp/_version.py || \
		{ echo "ERROR: Python version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@# Rust: read back through cargo's own TOML parser, not a regex over the file
	@test "$$(cd rust && cargo metadata --no-deps --locked --format-version 1 | jq -r '.packages[] | select(.name == "$(RS_CRATE)") | .version')" = "$(VERSION)" || \
		{ echo "ERROR: Rust crate version does not match $(VERSION). Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@./scripts/promote-migrating.sh --check $(VERSION)
	@# Verify lockfiles are frozen against their manifests
	@test "$$(jq -r '.version' typescript/package-lock.json)" = "$(VERSION)" -a "$$(jq -r '.packages[""].version' typescript/package-lock.json)" = "$(VERSION)" || \
		{ echo "ERROR: typescript/package-lock.json records a stale SDK version. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qxF '    basecamp-sdk ($(VERSION))' ruby/Gemfile.lock || \
		{ echo "ERROR: ruby/Gemfile.lock's PATH spec records a stale SDK version. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qxF '  basecamp-sdk ($(VERSION))' ruby/Gemfile.lock || \
		{ echo "ERROR: ruby/Gemfile.lock's CHECKSUMS entry records a stale SDK version. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@cd python && uv lock --check || \
		{ echo "ERROR: python/uv.lock is stale. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@test "$$(jq -r '.packages["../../../typescript"].version' conformance/runner/typescript/package-lock.json)" = "$(VERSION)" || \
		{ echo "ERROR: conformance/runner/typescript/package-lock.json records a stale SDK version. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@# The conformance Ruby/Python runner lockfiles are tracked (#670), so they
	@# are always present; a stale one breaks the frozen conformance installs (#671).
	@grep -qxF '    basecamp-sdk ($(VERSION))' conformance/runner/ruby/Gemfile.lock || \
		{ echo "ERROR: conformance/runner/ruby/Gemfile.lock records a stale SDK version. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qxF '  basecamp-sdk ($(VERSION))' conformance/runner/ruby/Gemfile.lock || \
		{ echo "ERROR: conformance/runner/ruby/Gemfile.lock's CHECKSUMS entry records a stale SDK version. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@(cd conformance/runner/python && uv lock --check) || \
		{ echo "ERROR: conformance/runner/python/uv.lock is stale. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@# Both Rust lockfiles record the crate version; --locked fails on a stale one.
	@# The runner's records it through its path dep on ../../../rust/basecamp-sdk.
	@(cd rust && cargo metadata --locked --format-version 1 > /dev/null) || \
		{ echo "ERROR: rust/Cargo.lock is stale. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@(cd conformance/runner/rust && cargo metadata --locked --format-version 1 > /dev/null) || \
		{ echo "ERROR: conformance/runner/rust/Cargo.lock is stale. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@grep -qF 'version = "$(VERSION)"' conformance/runner/rust/Cargo.lock || \
		{ echo "ERROR: conformance/runner/rust/Cargo.lock records a stale SDK version. Run 'make bump VERSION=$(VERSION)' first."; exit 1; }
	@# Lock freshness says nothing about `include`, the README path or metadata.
	@$(MAKE) rs-publish-check
	@git diff --quiet && git diff --cached --quiet || \
		{ echo "ERROR: Working tree has uncommitted changes. Commit first."; exit 1; }
	@# Verify we're on main — release tags must be on the default branch
	@BRANCH=$$(git rev-parse --abbrev-ref HEAD); \
	if [ "$$BRANCH" != "main" ]; then \
		echo "ERROR: Must be on main branch to release (currently on $$BRANCH)."; exit 1; \
	fi
	@# Push main first — release workflows verify the tag commit is reachable from origin/main
	git push origin main
	git tag "v$(VERSION)"
	git push origin "v$(VERSION)"
	@echo "Pushed v$(VERSION) — all SDK release workflows will trigger."
	@echo "Approve every publish at once with: make approve-release VERSION=$(VERSION)"

# Approve every publish of a release tag in one step: make approve-release VERSION=x.y.z
# Waits until each publish environment the release workflows name is pending,
# prints them, asks once, then approves them all as you. Each environment keeps
# its own required reviewers; this only saves the clicking. A person runs it.
.PHONY: approve-release
approve-release:
ifndef VERSION
	$(error VERSION is required. Usage: make approve-release VERSION=x.y.z)
endif
	@./scripts/approve-release "v$(VERSION)"

.PHONY: test-approve-release
test-approve-release:
	@ruby ./scripts/test-approve-release.rb

# Self-test for the api-compat job's "Check for breaking API changes" step:
# runs that step's own text from .github/workflows/test.yml against scratch
# modules with real apidiff, so the partitions it exempts from the verdict are
# shown to exempt nothing more. Needs apidiff on PATH, so it runs in the
# api-compat job beside the gate rather than in `check-targets`.
.PHONY: test-api-compat-gate
test-api-compat-gate:
	@./scripts/test-api-compat-gate

# Self-test for the MIGRATING.md heading promotion used by bump and release
.PHONY: test-promote-migrating
test-promote-migrating:
	@./scripts/test-promote-migrating.sh

# Self-test for scripts/retry-transient, which smithy-verify.yml wraps its
# Maven-resolving steps in: retries a 429/5xx, never a real failure.
.PHONY: test-retry-transient
test-retry-transient:
	@./scripts/test-retry-transient

# Self-test for scripts/gradle-cache-key, which keys the workflows' Gradle
# dependency caches: a release prep's version bump keeps the key, and every
# dependency-deciding change moves it.
.PHONY: test-gradle-cache-key
test-gradle-cache-key:
	@./scripts/test-gradle-cache-key

# Sync Smithy service version from spec/api-provenance.json
sync-spec-version:
	@./scripts/sync-spec-version.sh

# Check that the Smithy service version matches spec/api-provenance.json
sync-spec-version-check:
	@echo "==> Checking Smithy service version freshness..."
	@command -v jq > /dev/null 2>&1 || { echo "ERROR: jq not found. Install jq to run sync-spec-version-check (used by 'make check')."; exit 1; }
	@BC3_DATE=$$(jq -r '.bc3.date' spec/api-provenance.json); \
		SMITHY_VER=$$(sed -n 's/^  version: "\(.*\)"/\1/p' spec/basecamp.smithy | head -1); \
		if [ -z "$$BC3_DATE" ] || [ "$$BC3_DATE" = "null" ]; then echo "ERROR: Could not read bc3.date from spec/api-provenance.json"; exit 1; fi; \
		if [ "$$SMITHY_VER" != "$$BC3_DATE" ]; then echo "ERROR: Smithy service version is out of date. Run 'make sync-spec-version'"; exit 1; fi
	@echo "Smithy service version is up to date"

# Sync API_VERSION constants from openapi.json info.version
sync-api-version:
	@./scripts/sync-api-version.sh

# Check that API_VERSION constants match openapi.json info.version
sync-api-version-check:
	@echo "==> Checking API version freshness..."
	@command -v jq > /dev/null 2>&1 || { echo "ERROR: jq not found. Install jq to run sync-api-version-check (used by 'make check')."; exit 1; }
	@API_VER=$$(jq -r '.info.version' openapi.json); \
	ok=true; \
	grep -q "const APIVersion = \"$$API_VER\"" go/pkg/basecamp/version.go || ok=false; \
	grep -q "export const API_VERSION = \"$$API_VER\"" typescript/src/client.ts || ok=false; \
	grep -q "API_VERSION = \"$$API_VER\"" ruby/lib/basecamp/version.rb || ok=false; \
	grep -q "const val API_VERSION = \"$$API_VER\"" kotlin/sdk/src/commonMain/kotlin/com/basecamp/sdk/BasecampConfig.kt || ok=false; \
	grep -q "public static let apiVersion = \"$$API_VER\"" swift/Sources/Basecamp/BasecampConfig.swift || ok=false; \
	grep -q "API_VERSION = \"$$API_VER\"" python/src/basecamp/_version.py || ok=false; \
	grep -q "pub const API_VERSION: &str = \"$$API_VER\";" rust/basecamp-sdk/src/generated/mod.rs || ok=false; \
	if [ "$$ok" = false ]; then echo "ERROR: API_VERSION constants are out of date. Run 'make sync-api-version'"; exit 1; fi
	@echo "API version constants are up to date"

# Check the constants restated in prose (API_VERSION, bc3 provenance pin,
# SPEC §19's assertion-type table) against their machine-readable sources.
# Only HTML-comment-marked spans are checked; spec/doc-constants.json commits
# the exact per-file marker count so neither deleting a marker nor quietly
# adding an unrecorded one can silence the gate.
# The live run only ever proves the gate can say yes, so the self-test follows:
# it crafts each failure mode and asserts the gate rejects it.
doc-constants-check:
	@echo "==> Checking documentation constants..."
	@./scripts/check-doc-constants.sh
	@ruby ./scripts/test-doc-constants.rb

#------------------------------------------------------------------------------
# Go SDK targets (delegates to go/Makefile)
#------------------------------------------------------------------------------

.PHONY: go-test go-lint go-check go-clean go-clean-generated go-check-drift go-check-wrapper-drift go-check-generated-drift check-grouped-client-coverage test-check-grouped-client-coverage

go-test:
	@$(MAKE) -C go test

go-lint:
	@$(MAKE) -C go lint

go-check:
	@$(MAKE) -C go check

go-clean:
	@$(MAKE) -C go clean

# Remove the TRACKED generated Go client so `make -C go generate` rebuilds it.
# Deliberately not part of `clean`: clean must never delete tracked files (#668).
go-clean-generated:
	@$(MAKE) -C go clean-generated

# Check for drift between generated client and service layer
go-check-drift:
	@echo "==> Checking service layer drift..."
	@./scripts/check-service-drift.sh

# Check that the committed generated Go client is current. Regenerates
# client.gen.go (oapi-codegen + normalization) into a temp location and diffs;
# non-mutative and safe under `make -j`. Distinct from go-check-drift
# (operation-level coverage) and go-check-wrapper-drift (field-level): this is
# output freshness of the generated file itself.
go-check-generated-drift:
	@echo "==> Checking generated Go client drift..."
	@./scripts/check-go-generated-drift.sh

# Total accounting for the GROUPED generated client (generated.Client.Todos(),
# .Projects(), …). The third Go surface, and the one nothing else watches:
# go-check-drift compares generated operations against the hand-written
# go/pkg/basecamp wrappers, go-check-wrapper-drift compares their fields, and
# neither looks at the `$$opid` chain in go/templates/client.tmpl. ArchiveProject
# and UnarchiveProject shipped missing from it through TWO fully green `make`
# runs; a human reviewer caught it, and a gate should have.
#
# Every operationId must appear exactly once across go/grouped-client-inventory.yml.
# "Expose every operation in the tag" is NOT the invariant — the grouped surface is
# deliberately curated, and that rule is false for 14 of its 15 services.
check-grouped-client-coverage:
	@echo "==> Checking Go grouped-client coverage..."
	@./scripts/check-grouped-client-coverage

# Drive that gate from outside with adversarial inventories. Its live run only
# ever exercises the PASSING case, so nothing there proves it rejects anything —
# and a coverage gate that cannot fail converts "nobody checked" into "the gate
# says it is fine". Each case drives the real checker through its env seams
# against synthetic inputs in a tmpdir; the tracked tree is never written to.
test-check-grouped-client-coverage:
	@ruby ./scripts/test-check-grouped-client-coverage.rb

# Check for field-level drift between generated structs and hand-written
# wrappers in go/pkg/basecamp/. Sibling of go-check-drift; that check is
# operation-level, this one is field-level.
go-check-wrapper-drift:
	@echo "==> Running wrapper-drift checker tests..."
	@go test ./scripts/check-wrapper-drift/
	@echo "==> Checking wrapper field-level drift..."
	@go run ./scripts/check-wrapper-drift/

.PHONY: surface-coverage surface-coverage-test

# Report which SDK operations a downstream Go repository reaches, which it
# does not, and which of its SDK references are stale — Markdown for a pull
# request body. Coverage comes from call sites, type-checked on both sides;
# see scripts/surface-coverage/main.go. REPO is required; SDK defaults to this
# checkout (pass a release, e.g. SDK=v0.30.0, to fetch it from the module
# proxy instead).
#   make surface-coverage REPO=../basecamp-cli
#   make surface-coverage REPO=../basecamp-mcp-server SDK=v0.29.1
surface-coverage:
	@test -n "$(REPO)" || (echo "usage: make surface-coverage REPO=<downstream repo> [SDK=<release>]" && exit 1)
	@go run ./scripts/surface-coverage $(if $(SDK),-sdk $(SDK),-sdk-dir .) -repo $(REPO)

# The tool's own tests, including the check that every catalog operation has
# an exported SDK entry point the call graph can see.
surface-coverage-test:
	@echo "==> Running surface-coverage tests..."
	@go test ./scripts/surface-coverage/

.PHONY: auth-routable-check

# Check that hop-2-only primitives are not called outside the authenticated
# download path. Guards against regressing the @basecampAuthRoutableUrl contract.
auth-routable-check:
	@echo "==> Checking auth-routable consumer invariants..."
	@./scripts/check-auth-routable-consumers.sh

#------------------------------------------------------------------------------
# TypeScript SDK targets
#------------------------------------------------------------------------------

.PHONY: ts-install ts-generate ts-generate-services ts-build ts-test ts-typecheck ts-check ts-check-drift ts-lint-test-timers ts-clean

TS_NODE_STAMP := typescript/node_modules/.install-stamp

$(TS_NODE_STAMP): typescript/package-lock.json typescript/package.json
	@echo "==> Installing TypeScript dependencies..."
	cd typescript && npm ci
	@touch $(TS_NODE_STAMP)

ts-install: $(TS_NODE_STAMP)

ts-generate: ts-install
ts-generate-services: ts-install
ts-build: ts-install
ts-test: ts-install
ts-typecheck: ts-install

# Generate TypeScript types and metadata from OpenAPI
ts-generate:
	@echo "==> Generating TypeScript SDK..."
	cd typescript && npm run generate

# Generate TypeScript services from OpenAPI
ts-generate-services:
	@echo "==> Generating TypeScript services..."
	cd typescript && npx tsx scripts/generate-services.ts

# Build TypeScript SDK
ts-build:
	@echo "==> Building TypeScript SDK..."
	cd typescript && npm run build

# Run TypeScript tests
ts-test:
	@echo "==> Running TypeScript tests..."
	cd typescript && npm run test

# Run TypeScript type checking
ts-typecheck:
	@echo "==> Type checking TypeScript SDK..."
	cd typescript && npm run typecheck

# Check that committed generated TypeScript artifacts are current. Regenerates
# the whole src/generated/ tree (stripped OpenAPI, schema, metadata,
# path-mapping, services) into a temp project and diffs; non-mutative and safe
# under `make -j`.
ts-check-drift: ts-install
	@echo "==> Checking TypeScript generated code drift..."
	@./scripts/check-typescript-service-drift.sh

# Forbid scheduling an abort() on a wall-clock timer in typescript/tests/ — the
# shape that flaked in #655 and again in #783. An oxlint JS plugin rather than a
# grep: the AST can tell a timer that SCHEDULES the abort from one the abort is
# racing, and a proximity selector cannot (see the rule's header).
#
# The self-test runs beside it, not only when someone edits the rule. oxlint's
# JS plugin API is alpha and un-semvered behind a caret range, so a bump that
# stopped dispatching the visitor would leave lint-test-timers exiting 0 while
# matching nothing; the self-test asserts the rule still FIRES on the two forms
# #783 removed, which turns that fail-open into a build failure.
ts-lint-test-timers: ts-install
	@echo "==> Checking for timer-scheduled aborts in TypeScript tests..."
	cd typescript && npm run --silent test:lint-rules
	cd typescript && npm run --silent lint:test-timers

# Run all TypeScript checks
# The compiled generators' half of the verb-inversion gate. Nothing else in the
# repository can see a regression in them: their drift checks regenerate from the
# committed openapi.json, which declares only verbs they emit, so all four could
# revert to silently skipping an unknown verb with every drift check still green.
# Each runs the real generator binary against a spec carrying a HEAD operation
# and asserts a named refusal that writes nothing and destroys nothing.
# scripts/test-generator-verb-inversion.rb covers Ruby, Python and jq.
.PHONY: ts-test-verb-refusal kt-test-verb-refusal swift-test-verb-refusal rs-test-verb-refusal

ts-test-verb-refusal: ts-install
	@./scripts/test-compiled-generator-refusal typescript

# This target builds the generator distribution in kotlin/, so it collides with
# every other Gradle build in that project directory and joins the kotlin/ chain
# (rationale at smithy-mapper-test). It goes at the HEAD rather than the tail:
# scripts/test-check-gradle-serialization.rb chains its probe targets after
# conformance-kotlin, so the tail is load-bearing for that self-test and a new
# target appended there would read as an unordered sibling of every probe.
kt-test-verb-refusal:
	cd kotlin && ./gradlew --quiet :generator:installDist
	@./scripts/test-compiled-generator-refusal kotlin

# swift-test-verb-refusal is defined in the Swift section below, not here: it is
# HAS_SWIFT-gated and that variable is assigned further down the file, so an
# `ifdef` at this point would read as undefined and skip unconditionally.

rs-test-verb-refusal:
	@./scripts/test-compiled-generator-refusal rust

ts-check: ts-check-drift ts-typecheck ts-lint-test-timers ts-test ts-test-verb-refusal
	@echo "==> TypeScript SDK checks passed"

# Clean TypeScript build artifacts
ts-clean:
	@echo "==> Cleaning TypeScript SDK..."
	rm -rf typescript/dist typescript/node_modules

#------------------------------------------------------------------------------
# Ruby SDK targets
#------------------------------------------------------------------------------

.PHONY: rb-generate rb-generate-services rb-build rb-test rb-check rb-check-drift rb-doc rb-clean

# Generate Ruby types and metadata from OpenAPI
rb-generate:
	@echo "==> Generating Ruby SDK types and metadata..."
# Redirected to a TEMPORARY file and moved into place, not straight at the
# committed artifact. The shell truncates a redirect target before the command
# runs, so `> metadata.json` emptied the committed file and only then let the
# extractor refuse — turning every fail-closed refusal in that walker into data
# loss, a layer below the generator's own ordering.
	# Every path here is relative to ruby/, because the `cd` is still in effect in
	# the `||` branch — a cleanup written as `ruby/lib/...` resolved to
	# `ruby/ruby/lib/...` and left the fragment it was meant to remove.
	cd ruby && { ruby scripts/generate-metadata.rb > lib/basecamp/generated/metadata.json.tmp \
	  && mv lib/basecamp/generated/metadata.json.tmp lib/basecamp/generated/metadata.json \
	  || { rm -f lib/basecamp/generated/metadata.json.tmp; exit 1; }; }
	cd ruby && { ruby scripts/generate-types.rb > lib/basecamp/generated/types.rb.tmp \
	  && mv lib/basecamp/generated/types.rb.tmp lib/basecamp/generated/types.rb \
	  || { rm -f lib/basecamp/generated/types.rb.tmp; exit 1; }; }
	@echo "Generated lib/basecamp/generated/metadata.json and types.rb"

# Generate Ruby services from OpenAPI
rb-generate-services:
	@echo "==> Generating Ruby services..."
	cd ruby && ruby scripts/generate-services.rb

# Build Ruby SDK (install deps)
RB_STAMP := ruby/.bundle/.install-stamp

$(RB_STAMP): ruby/Gemfile ruby/Gemfile.lock ruby/basecamp-sdk.gemspec
	@echo "==> Installing Ruby dependencies..."
	cd ruby && bundle install
	@mkdir -p $(dir $(RB_STAMP))
	@touch $(RB_STAMP)

rb-build: $(RB_STAMP)

# Run Ruby tests
rb-test: rb-build
	@echo "==> Running Ruby tests..."
	cd ruby && bundle exec rake test

# Check that committed generated Ruby artifacts are current. Regenerates
# metadata.json, types.rb, and the service files and diffs; non-mutative. The
# metadata/types diff canonicalizes the embedded generation timestamp.
rb-check-drift:
	@echo "==> Checking Ruby generated code drift..."
	@./scripts/check-ruby-service-drift.sh

# Run all Ruby checks
rb-check: rb-check-drift rb-test
	@echo "==> Running Ruby linter..."
	cd ruby && bundle exec rubocop
	@echo "==> Ruby SDK checks passed"

# Generate Ruby documentation
rb-doc: rb-build
	@echo "==> Generating Ruby documentation..."
	cd ruby && bundle exec rake doc
	@echo "Documentation generated in ruby/doc/"

# Clean Ruby build artifacts
rb-clean:
	@echo "==> Cleaning Ruby SDK..."
	rm -rf ruby/.bundle ruby/vendor ruby/doc ruby/coverage

#------------------------------------------------------------------------------
# Python SDK targets
#------------------------------------------------------------------------------

.PHONY: py-generate py-generate-services py-build py-test py-typecheck py-check py-check-drift py-clean

py-generate: py-generate-services
	cd python && uv run python scripts/generate_types.py
	cd python && uv run python scripts/generate_metadata.py
	cd python && uv run ruff format src/basecamp/generated/

py-generate-services:
	cd python && uv run python scripts/generate_services.py

py-build:
	cd python && uv sync --dev

py-test:
	cd python && uv run pytest --cov --cov-report=term-missing --cov-fail-under=60

py-typecheck:
	cd python && uv run mypy src/basecamp/ --ignore-missing-imports

py-check: py-check-drift py-test py-typecheck
	cd python && uv run ruff check src/ tests/
	cd python && uv run ruff format --check src/ tests/

py-check-drift:
	@echo "==> Checking Python service drift..."
	@./scripts/check-python-service-drift.sh

py-clean:
	rm -rf python/dist python/.pytest_cache python/src/*.egg-info python/.venv

#------------------------------------------------------------------------------
# Rust SDK targets
#------------------------------------------------------------------------------

# rust/ is a Cargo workspace (basecamp-sdk + generator); the conformance runner
# is its own workspace at conformance/runner/rust with a path dep on the crate.
# Every cargo invocation passes --locked: both Cargo.lock files are tracked, so
# a stale one fails the build here rather than being rewritten mid-check and
# tripping assert-lockfiles-unchanged after the fact.
RS_CRATE := basecamp-sdk

.PHONY: rs-build rs-test rs-lint rs-doc rs-deny rs-generate-services rs-check-drift rs-publish-check rs-check rs-clean rs-fmt

rs-build:
	@echo "==> Building Rust SDK..."
	cd rust && cargo build --workspace --locked

# Feature matrix (default, --no-default-features, --all-features) plus the
# compiled examples: a README snippet that stops compiling is a docs bug the
# doctests alone would miss when the fence is `no_run`. Without default
# features the crate ships no transport, so that lane builds the library and
# runs its unit tests; the integration tests under tests/ drive wiremock
# through the shipped reqwest client by design and run in the other two.
rs-test:
	@echo "==> Running Rust tests..."
	cd rust && cargo test --workspace --all-features --locked
	cd rust && cargo build -p $(RS_CRATE) --no-default-features --locked
	cd rust && cargo test -p $(RS_CRATE) --no-default-features --lib --locked
	cd rust && cargo test -p $(RS_CRATE) --locked
	cd rust && cargo build -p $(RS_CRATE) --examples --locked

rs-fmt:
	cd rust && cargo fmt --all

rs-lint:
	@echo "==> Linting Rust SDK..."
	cd rust && cargo fmt --all --check
	cd rust && cargo clippy --workspace --all-targets --all-features --locked -- -D warnings

# Broken intra-doc links and missing docs fail the build; -D warnings is
# applied here rather than in [lints] so a local `cargo build` still succeeds
# with a warning the developer can see.
rs-doc:
	@echo "==> Building Rust docs..."
	cd rust && RUSTDOCFLAGS="-D warnings" cargo doc --no-deps --all-features -p $(RS_CRATE) --locked

# One advisory/licence/bans gate over BOTH Cargo workspaces, from the checked-in
# rust/deny.toml (the runner workspace points at the same file). cargo-audit is
# deliberately not run beside it — same RustSec database, one tool.
rs-deny:
	@command -v cargo-deny >/dev/null || (echo "Install cargo-deny: cargo install cargo-deny --locked (or brew install cargo-deny)" && exit 1)
	@echo "==> cargo deny (rust + conformance/runner/rust)..."
	cargo deny --manifest-path rust/Cargo.toml --locked check
	cargo deny --manifest-path conformance/runner/rust/Cargo.toml --config rust/deny.toml --locked check

# Regenerate rust/basecamp-sdk/src/generated from openapi.json + behavior-model.json
# The generator resolves openapi.json, behavior-model.json and its own names.toml
# from the repository root (`--root`, defaulting to the workspace's parent) and
# writes rust/basecamp-sdk/src/generated unless `--output` says otherwise.
rs-generate-services:
	@echo "==> Generating Rust SDK from OpenAPI..."
	cd rust && cargo run -q --locked -p $(RS_CRATE)-generator

# Non-mutating regenerate + diff (the Swift/Python shape)
rs-check-drift:
	@echo "==> Checking Rust service drift..."
	@./scripts/check-rust-service-drift.sh

# Metadata, `include`, README path, no path deps: everything crates.io would
# reject that lockfile freshness says nothing about. Run before the tag exists.
# --allow-dirty so the develop loop passes on an uncommitted edit; the release
# workflow packages from a clean checkout and asserts it.
rs-publish-check:
	@echo "==> cargo publish --dry-run..."
	cd rust && cargo publish -p $(RS_CRATE) --dry-run --locked --allow-dirty

# The {lang}-check contract: exactly what CI's test-rust job runs on stable.
rs-check: rs-lint rs-test rs-doc rs-deny rs-check-drift rs-publish-check rs-test-verb-refusal

rs-clean:
	rm -rf rust/target conformance/runner/rust/target

#------------------------------------------------------------------------------
# Conformance Test targets
#------------------------------------------------------------------------------

.PHONY: conformance conformance-runner-tests conformance-runner-tests-go conformance-runner-tests-python conformance-runner-tests-ruby conformance-runner-tests-kotlin conformance-runner-tests-swift conformance-runner-tests-rust check-runner-test-reachability conformance-go conformance-go-replay conformance-kotlin conformance-kotlin-replay conformance-typescript conformance-typescript-live conformance-ruby conformance-ruby-replay conformance-python conformance-python-replay conformance-swift conformance-rust conformance-build conformance-live conformance-canary oauth-fixtures-check oauth-token-fixtures-check event-feed-fixtures-check event-feed-digest-fixtures-check conformance-fixtures-check check-search-fixture-copy check-fixture-execution

# NOTE: conformance-swift and conformance-runner-tests-swift are defined in the
# Swift SDK targets section below — their IS_MACOS conditional must parse after
# that variable is defined.

# Pinned validator for the data-only OAuth discovery fixtures. Run via uvx so the
# version is reproducible without a global install; the schema is separate from
# the operation-dispatch conformance/schema.json (unusable for OAuth data).
CHECK_JSONSCHEMA_VERSION := 0.35.0

# Validate OAuth resource-first discovery fixtures against their JSON Schema.
oauth-fixtures-check:
	@echo "==> Validating OAuth discovery fixtures..."
	uvx --from 'check-jsonschema==$(CHECK_JSONSCHEMA_VERSION)' check-jsonschema \
		--schemafile conformance/oauth/schema.json conformance/oauth/fixtures/*.json

# Validate OAuth token wire-behavior fixtures (RFC 8707 resource echo/decode)
# against their JSON Schema. A separate family from conformance/oauth/ — that
# schema is discovery-only and every discovery harness globs its whole fixtures
# directory, so token cases must live here.
oauth-token-fixtures-check:
	@echo "==> Validating OAuth token fixtures..."
	uvx --from 'check-jsonschema==$(CHECK_JSONSCHEMA_VERSION)' check-jsonschema \
		--schemafile conformance/oauth-token/schema.json conformance/oauth-token/fixtures/*.json

event-feed-fixtures-check:
	@echo "==> Validating event-feed scenario fixtures..."
	uvx --from 'check-jsonschema==$(CHECK_JSONSCHEMA_VERSION)' check-jsonschema \
		--check-metaschema conformance/event-feed/schema.json
	uvx --from 'check-jsonschema==$(CHECK_JSONSCHEMA_VERSION)' check-jsonschema \
		--schemafile conformance/event-feed/schema.json conformance/event-feed/fixtures/*.json
	@echo "==> Verifying event-feed schema pins via derived mutants..."
	python3 scripts/check-event-feed-pin-probes.py \
		conformance/event-feed/schema.json conformance/event-feed/pin-probes '$(CHECK_JSONSCHEMA_VERSION)'

event-feed-digest-fixtures-check:
	@echo "==> Validating event-feed srv2 digest vectors..."
	uvx --from 'check-jsonschema==$(CHECK_JSONSCHEMA_VERSION)' check-jsonschema \
		--check-metaschema conformance/event-feed-digest/schema.json
	uvx --from 'check-jsonschema==$(CHECK_JSONSCHEMA_VERSION)' check-jsonschema \
		--schemafile conformance/event-feed-digest/schema.json conformance/event-feed-digest/fixtures/*.json

# Validate every conformance/tests/*.json entry against conformance/schema.json.
# This is the AUTHORITATIVE enforcement of the per-case schema — including the
# mockResponses oneOf (exactly one of status or networkError:true). The runners
# don't schema-validate fixtures, so without this a malformed fixture (e.g.
# {status:204, networkError:false}) would only be caught, if at all, by each
# runner's looser runtime backstop. tests.schema.json wraps schema.json as an
# array so check-jsonschema validates each element of the array-shaped files.
#
# Schema validation checks the fixture FORMAT, not that a mock body still
# decodes into the generated models. The runners enforce that (Kotlin/Swift
# fail loudly on a body that no longer matches) — except where a fixture
# declares errorRaised, which deliberately switches that policy off. The
# control-sibling gate below is what keeps those fixtures honest.
#
# The metaschema pass runs FIRST because validating fixtures against a schema
# that is not itself a valid schema proves nothing. Draft 2020-12 requires every
# value under `properties` to be a schema object or boolean, so an annotation
# like `$comment` placed there declares a property of that name with a string
# for a schema — accepted silently by the fixture pass, rejected by any
# validator that meta-validates first.
#
# The self-test runs after the live check for the same reason the gate exists:
# pointed only at the valid fixture set, the gate proves it can say yes and
# nothing else. Several of its rejections — a kill case answering 204 above all
# — are invisible to both the schema pass and every runner, so a regression that
# removed them would show up as a clean `make conformance` and nowhere else.
conformance-fixtures-check:
	@echo "==> Validating conformance schemas against the JSON Schema metaschema..."
	uvx --from 'check-jsonschema==$(CHECK_JSONSCHEMA_VERSION)' check-jsonschema \
		--check-metaschema conformance/schema.json conformance/tests.schema.json
	@echo "==> Validating conformance fixtures against schema.json..."
	uvx --from 'check-jsonschema==$(CHECK_JSONSCHEMA_VERSION)' check-jsonschema \
		--schemafile conformance/tests.schema.json conformance/tests/*.json
	@echo "==> Checking errorRaised fixtures have body-pinning control siblings..."
	python3 conformance/check_kill_case_controls.py
	@echo "==> Self-testing the control-sibling gate's rejections..."
	@python3 conformance/test_check_kill_case_controls.py
	@$(MAKE) check-search-fixture-copy

# Pin conformance/tests/search.json's mock bodies to spec/fixtures/search/
# results.json. The two fixture systems have no $$ref mechanism between them, so
# the conformance bodies are a COPY, and conformance-fixtures-check validates
# their format rather than their fidelity. Named separately as well as run above
# so it can be invoked directly after editing either side.
check-search-fixture-copy:
	@python3 scripts/check-search-fixture-copy.py

# Unit-test the runners' own assertion helpers.
#
# The runners are test harnesses, but their assertion logic is code like any
# other, and its bounds branches never execute against a fixture that passes.
# #563 shipped a delayBetweenRequests check that vacuously passed when the gap
# it named did not exist; nothing caught it because every committed fixture
# supplied the gap. These pin the branches the fixtures cannot reach.
#
# errorRaised (#576) is the same shape: every fixture declaring it is one the
# SDK does refuse, so its failing branch is unreachable from conformance/tests/
# and a handler that accepted everything would look green in all seven runners.
#
# Every recipe below DISCOVERS its suites; none names a test file. #572: the
# Python and Ruby lines used to name `test_delay_gaps.py` / `delay_gaps_test.rb`
# explicitly, so `test_replay_runner.py` and `replay_runner_test.rb` sat in the
# tree executed by nothing — the same "assertion code nothing exercises" shape
# these targets exist to close. Adding a runner test must be enough to run it.
# `scripts/check-runner-test-reachability` enforces both halves: no recipe (here
# or in CI) may name a test file, and every test-bearing file must sit where its
# language's discovery finds it.
#
# Split per language so CI's per-language jobs can call the make target for
# their own toolchain — one definition of what "run the runner tests" means,
# instead of a second enumeration in .github/workflows/test.yml.
conformance-runner-tests: conformance-runner-tests-go conformance-runner-tests-python conformance-runner-tests-ruby conformance-runner-tests-kotlin conformance-runner-tests-swift conformance-runner-tests-rust
	@echo "==> Conformance runner unit tests passed"

conformance-runner-tests-go:
	@echo "==> Running Go conformance runner unit tests..."
	cd conformance/runner/go && go test ./...

# Bare `pytest` discovers test_*.py and *_test.py under the runner directory.
# Collecting nothing is exit 5, so an empty suite fails rather than green-passes.
#
# The runner lockfiles (Gemfile.lock, uv.lock) are TRACKED (#670), so every
# install here runs frozen: `uv sync --locked` fails if uv.lock is missing or
# out of date, and BUNDLE_FROZEN=true installs from Gemfile.lock without
# writing it back — a version bump or dependency change must regenerate the
# lockfile in the same commit instead of rewriting it silently at run time.
conformance-runner-tests-python:
	@echo "==> Running Python conformance runner unit tests..."
	cd conformance/runner/python && uv sync --locked --quiet && uv run python -m pytest -q

# Ruby has no runner-level test task, so discovery is hand-rolled here.
#
# It RECURSES, via find. `go test ./...`, pytest and vitest all walk
# subdirectories; a top-level `for f in *_test.rb` did not, which made Ruby the
# one arm where a test file's PLACEMENT silently decided whether it ran.
# conformance/runner/ruby/nested/probe_test.rb was executed by nothing while
# scripts/check-runner-test-reachability — which fnmatched basenames over a
# recursive find — certified it reachable. Recursing here is what makes that
# check's basename model true. The check derives this scope back out of the
# recipe below (see its `ruby_discovery_scope`), so reverting to a top-level
# glob re-arms the placement tooth rather than reopening the hole.
#
# vendor/ and .bundle/ are pruned: `bundle install --path` puts third-party gem
# suites there, and those are not ours to run.
#
# It aborts when discovery matches nothing: a rename that empties it must fail
# loudly, not report success over zero files.
conformance-runner-tests-ruby:
	@echo "==> Running Ruby conformance runner unit tests..."
	@cd conformance/runner/ruby && BUNDLE_FROZEN=true bundle install --quiet && \
	files=$$(find . \( -name vendor -o -name .bundle \) -prune -o \
		-type f -name '*_test.rb' -print | sort); \
	if [ -z "$$files" ]; then \
		echo "ERROR: no *_test.rb files found under conformance/runner/ruby" >&2; \
		exit 1; \
	fi; \
	for f in $$files; do \
		echo "  --> $$f"; \
		bundle exec ruby "$$f" || exit 1; \
	done

# ORDER-ONLY EDGE: head of the kotlin/ chain; rationale at smithy-mapper-test.
conformance-runner-tests-kotlin: | kt-test-verb-refusal
	@echo "==> Running Kotlin conformance runner unit tests..."
	cd kotlin && ./gradlew --quiet :conformance:test

# `cargo test` compiles every #[test] in the runner crate's module tree, so
# discovery is the toolchain's and no file is named here (#572). --locked: the
# runner Cargo.lock is tracked and records the SDK's version through its path
# dep, so a stale one must fail rather than be rewritten mid-check.
conformance-runner-tests-rust:
	@echo "==> Running Rust conformance runner unit tests..."
	cd conformance/runner/rust && cargo test --locked

# Wipes the manifest directory before ANY conformance runner writes to it, so
# "seven manifests present" means "seven runners reported in this run" rather than
# "six reported and a seventh is left over from a different machine".
#
# An ORDER-ONLY prerequisite (`|`) shared by all seven language targets, which is
# what makes it correct under `make -j`: make builds a prerequisite to
# completion before any dependent starts, and builds this phony target once per
# invocation — so the reset cannot race the runners it protects. Ordering it as
# a plain prerequisite of the aggregate `conformance` target would not do that;
# sibling prerequisites may run concurrently, and a reset racing the runners
# would delete the output it exists to guarantee.
#
# It fires for a single-language run too (`make conformance-go` clears the
# directory). That is deliberate and fail-safe: the directory then holds only
# what this invocation produced, so the gate sees fewer manifests and goes
# partial rather than silently mixing runs.
.PHONY: conformance-manifests-reset
conformance-manifests-reset:
	@rm -rf conformance/manifests

conformance-go conformance-kotlin conformance-typescript conformance-ruby \
conformance-python conformance-swift conformance-rust: | conformance-manifests-reset

# Build conformance test runner
conformance-build:
	@echo "==> Building conformance test runner..."
	cd conformance/runner/go && go build -o conformance-runner .

# Run Go conformance tests
conformance-go: conformance-build
	@echo "==> Running Go conformance tests..."
	cd conformance/runner/go && ./conformance-runner

# Run Go wire-replay against snapshots written by the TS live runner.
# Required env: WIRE_REPLAY_DIR, BASECAMP_BACKEND. Opt-in: not in `make check`.
conformance-go-replay:
	@echo "==> Running Go wire-replay runner..."
	@test -n "$$WIRE_REPLAY_DIR" || (echo "WIRE_REPLAY_DIR is required" >&2; exit 1)
	@test -n "$$BASECAMP_BACKEND" || (echo "BASECAMP_BACKEND is required" >&2; exit 1)
	cd conformance/runner/go && go run .

# Run Kotlin conformance tests
# ORDER-ONLY EDGE: tail of the kotlin/ chain (#674); rationale at
# smithy-mapper-test. Standalone `make conformance-kotlin` therefore also runs
# kt-test and the runner tests. CI is unaffected: its Kotlin job invokes
# `./gradlew :conformance:run` directly, not this target.
conformance-kotlin: | kt-test
	@echo "==> Running Kotlin conformance tests..."
	cd kotlin && ./gradlew :conformance:run

# Run Kotlin wire-replay against snapshots written by the TS live runner.
# Required env: WIRE_REPLAY_DIR, BASECAMP_BACKEND. Opt-in: not in `make check`.
conformance-kotlin-replay:
	@echo "==> Running Kotlin wire-replay runner..."
	@test -n "$$WIRE_REPLAY_DIR" || (echo "WIRE_REPLAY_DIR is required" >&2; exit 1)
	@test -n "$$BASECAMP_BACKEND" || (echo "BASECAMP_BACKEND is required" >&2; exit 1)
	cd kotlin && ./gradlew --quiet :conformance:runReplay

# Run TypeScript conformance tests.
#
# Depends on ts-build rather than reinstalling the SDK from the runner's own
# pretest hook. The runner consumes typescript/ through a `file:` link, so it
# needs the SDK installed and built — but typescript/node_modules is SHARED with
# ts-check, and `npm ci` deletes node_modules before it installs. A reinstall
# driven from here would race a sibling TypeScript target under `make -j` and
# delete dependencies out from under it. Routing through ts-build puts the
# install behind the ts-install stamp, which make serialises for us; the runner's
# own `npm ci` then touches only its private node_modules.
conformance-typescript: ts-build
	@echo "==> Running TypeScript conformance tests..."
	cd conformance/runner/typescript && npm ci && npm test

# Run TypeScript live canary against a real Basecamp backend.
#
# Required env: BASECAMP_LIVE=1, BASECAMP_TOKEN, BASECAMP_ACCOUNT_ID.
# Optional env: BASECAMP_HOST (origin only, e.g. https://3.basecampapi.com —
# runner appends /{accountId}); BASECAMP_BACKEND=bc4|bc5 to namespace
# snapshots; LIVE_RECORD_DIR to persist wire snapshots for downstream
# replay/compare. Opt-in: not invoked by `make check`.
conformance-typescript-live: ts-build
	@echo "==> Running TypeScript live canary..."
	cd conformance/runner/typescript && npm ci && BASECAMP_LIVE=1 npm test

# Run Ruby conformance tests. Frozen install: the runner Gemfile.lock is
# tracked (#670), so the install must never rewrite it — see
# conformance-runner-tests-python for the full rationale.
conformance-ruby:
	@echo "==> Running Ruby conformance tests..."
	cd conformance/runner/ruby && BUNDLE_FROZEN=true bundle install --quiet && ruby runner.rb

# Run Ruby wire-replay against snapshots written by the TS live runner.
# Required env: WIRE_REPLAY_DIR, BASECAMP_BACKEND. Opt-in: not in `make check`.
conformance-ruby-replay:
	@echo "==> Running Ruby wire-replay runner..."
	@test -n "$$WIRE_REPLAY_DIR" || (echo "WIRE_REPLAY_DIR is required" >&2; exit 1)
	@test -n "$$BASECAMP_BACKEND" || (echo "BASECAMP_BACKEND is required" >&2; exit 1)
	cd conformance/runner/ruby && BUNDLE_FROZEN=true bundle install --quiet && ruby replay-runner.rb

# Run Python conformance tests. Frozen install: the runner uv.lock is tracked
# (#670) — see conformance-runner-tests-python for the full rationale.
conformance-python:
	@echo "==> Running Python conformance tests..."
	cd conformance/runner/python && uv sync --locked && uv run python runner.py

# Run Python wire-replay against snapshots written by the TS live runner.
# Required env: WIRE_REPLAY_DIR, BASECAMP_BACKEND. Opt-in: not in `make check`.
conformance-python-replay:
	@echo "==> Running Python wire-replay runner..."
	@test -n "$$WIRE_REPLAY_DIR" || (echo "WIRE_REPLAY_DIR is required" >&2; exit 1)
	@test -n "$$BASECAMP_BACKEND" || (echo "BASECAMP_BACKEND is required" >&2; exit 1)
	cd conformance/runner/python && uv sync --locked && uv run python replay_runner.py

# Run Rust conformance tests. The runner is its own Cargo workspace with a
# path dep on rust/basecamp-sdk; --locked for the reason every other Rust
# recipe has it.
# A debug build: the runner answers from a scripted transport, so the release
# build the devex standard names buys nothing here but compile time.
conformance-rust:
	@echo "==> Running Rust conformance tests..."
	cd conformance/runner/rust && cargo run --locked -q

# Run all conformance tests
conformance: oauth-fixtures-check oauth-token-fixtures-check event-feed-fixtures-check event-feed-digest-fixtures-check conformance-fixtures-check conformance-runner-tests conformance-go conformance-kotlin conformance-typescript conformance-ruby conformance-python conformance-swift conformance-rust
	@echo "==> Conformance tests passed"

# Orchestrate one canary pass against a single backend:
#   1. TS captures canonical wire snapshots (live HTTP).
#   2. Each replay runner decodes those snapshots through its SDK + walks raw JSON.
#
# Required env (passed through to children):
#   BASECAMP_TOKEN, BASECAMP_ACCOUNT_ID, BASECAMP_BACKEND, LIVE_RECORD_DIR
# (BASECAMP_LIVE=1 is set by the conformance-typescript-live recipe itself.)
#
# The four replay runners run sequentially after the TS capture completes
# (the per-language replays need the wire snapshots TS just wrote). They
# read from `$$LIVE_RECORD_DIR/$$BASECAMP_BACKEND/wire/` and write to
# `$$LIVE_RECORD_DIR/$$BASECAMP_BACKEND/decode/<lang>/`. Failures in any
# stage fail the orchestrator, but no stage's failure stops the stages after
# it: a TS schema failure, or one runner's decode failure, would otherwise hide
# every other runner's result. Each runner likewise fails a test whose snapshot
# is missing without refusing to replay the rest.
#
# check-replay-decoder-parity runs FIRST, as a prerequisite: a fixture
# operation missing from a replay decoder map makes the replay half of this
# target impossible, and the runners only discover that after the ~30-minute
# live capture has already finished. The static check answers the same question
# in 0.3s. (#553 — the four maps were 20 operations behind and nothing said so.)
#
# Opt-in target: not invoked by `make check`.
conformance-live: check-replay-decoder-parity
	@test -n "$$LIVE_RECORD_DIR" || (echo "LIVE_RECORD_DIR is required" >&2; exit 1)
	@test -n "$$BASECAMP_BACKEND" || (echo "BASECAMP_BACKEND is required" >&2; exit 1)
	@test -n "$$BASECAMP_TOKEN" || (echo "BASECAMP_TOKEN is required" >&2; exit 1)
	@test -n "$$BASECAMP_ACCOUNT_ID" || (echo "BASECAMP_ACCOUNT_ID is required" >&2; exit 1)
	@# Canonicalize LIVE_RECORD_DIR before fanning out: the capture and
	@# replay recipes each `cd` into their runner directory, so a relative
	@# path (e.g. the documented tmp/live-canary) would scatter snapshots
	@# under conformance/runner/*/ while the pairwise compare reads from
	@# the repo root — missing-snapshot errors instead of a comparison.
	@# The canonical path goes to each child as a command-line assignment:
	@# `make conformance-live LIVE_RECORD_DIR=tmp/x` puts the relative value
	@# in MAKEFLAGS, where it would override an environment assignment.
	@LRD="$$LIVE_RECORD_DIR"; case "$$LRD" in /*) ;; *) LRD="$$(pwd)/$$LRD" ;; esac; \
	if [ -n "$$(ls -A "$$LRD/$$BASECAMP_BACKEND/wire" 2>/dev/null)" ]; then \
		echo "ERROR: $$LRD/$$BASECAMP_BACKEND/wire holds snapshots from an earlier run." >&2; \
		echo "Every replay runs even when capture fails, so a stale snapshot would stand in for" >&2; \
		echo "this run's missing one. Point LIVE_RECORD_DIR at a fresh directory" >&2; \
		echo "(conformance-canary clears its own)." >&2; \
		exit 2; \
	fi; \
	echo "==> conformance-live: capturing canonical wire snapshots (TypeScript)..." && \
	status=0; \
	$(MAKE) conformance-typescript-live LIVE_RECORD_DIR="$$LRD" || status=1; \
	echo "==> Running cross-language wire-replay against just-captured snapshots..." && \
	$(MAKE) conformance-ruby-replay WIRE_REPLAY_DIR="$$LRD" || status=1; \
	$(MAKE) conformance-python-replay WIRE_REPLAY_DIR="$$LRD" || status=1; \
	$(MAKE) conformance-go-replay WIRE_REPLAY_DIR="$$LRD" || status=1; \
	$(MAKE) conformance-kotlin-replay WIRE_REPLAY_DIR="$$LRD" || status=1; \
	exit $$status
	@echo "==> conformance-live: capture + replay complete for backend $$BASECAMP_BACKEND"

# Top-level live canary: a single-backend conformance pass against production
# BC5. BC5 replaced BC4 in production, so there is one live backend — capture
# BC5 wire snapshots through the typed surface, schema-validate, and 4-language
# decode-replay. The former pairwise BC4↔BC5 comparison is retired (no live BC4
# to compare against); see COORDINATION.md.
#
# Required env:
#   BASECAMP_TOKEN, BASECAMP_ACCOUNT_ID, BASECAMP_HOST (production BC5 origin)
# Optional env:
#   LIVE_RECORD_DIR (snapshot root; defaults to tmp/live-canary)
#
# Snapshot dirs are namespaced by backend label:
# $$LIVE_RECORD_DIR/bc5/{wire,decode}/. The label is also the fixture-override
# prefix (BASECAMP_BC5_* — see conformance/runner/typescript/fixtures.ts). This
# canary always uses `bc5` (production runs BC5); the pass below pins it as a
# sub-make command-line variable so a caller's `make BASECAMP_BACKEND=... ` can't
# retarget the snapshot/fixture namespace.
conformance-canary:
	@test -n "$$BASECAMP_TOKEN" || (echo "BASECAMP_TOKEN is required" >&2; exit 2)
	@test -n "$$BASECAMP_ACCOUNT_ID" || (echo "BASECAMP_ACCOUNT_ID is required" >&2; exit 2)
	@test -n "$$BASECAMP_HOST" || (echo "BASECAMP_HOST is required (production BC5 origin, e.g. https://3.basecampapi.com)" >&2; exit 2)
	@# Defaults resolve in the recipe shell, NOT via target-specific `?=`:
	@# make 3.81 (macOS /usr/bin/make) leaks target-specific `?=` into a
	@# global override that clobbers the caller's environment to empty for
	@# every OTHER target's recipe — breaking conformance-live's
	@# required-env guards whenever this makefile is loaded.
	@#
	@# The rm -rf lives on its own recipe line, separate from the $(MAKE)
	@# invocations: under `make -n`, lines containing $(MAKE) are still
	@# executed (with -n propagated to the sub-make), so folding the rm into
	@# that line would delete snapshots during a dry-run.
	@# Guard against a catastrophic rm -rf: strip ALL trailing slashes (a
	@# single strip would let '///' through as '//' ≈ root), then refuse
	@# "", ".", "/" (repo checkout / filesystem root) and any '..' PATH
	@# SEGMENT (leading, trailing, interior, or the whole path); finally,
	@# canonicalize an EXISTING dir (cd + pwd -P) into a separate GUARD
	@# variable for the checkout-ancestor check, so non-canonical
	@# spellings ('/x//y', symlinks into the checkout) can't slip past the
	@# string compare — a failed cd empties the guard value, which the
	@# ancestor pattern then refuses. The rm itself uses the ORIGINAL
	@# path: when LIVE_RECORD_DIR is a symlink, rm removes the link, not
	@# the tree it points to. A '..'
	@# inside a segment (tmp/live-canary..pr308) is benign and allowed.
	@LRD="$${LIVE_RECORD_DIR:-tmp/live-canary}"; LRD_ORIG="$$LRD"; \
	while [ "$${LRD%/}" != "$$LRD" ]; do LRD="$${LRD%/}"; done; \
	case "$$LRD" in \
	  ""|"."|"/") echo "ERROR: refusing rm -rf on unsafe LIVE_RECORD_DIR='$$LRD_ORIG'" >&2; exit 2 ;; \
	  ".."|"../"*|*"/.."|*"/../"*) echo "ERROR: refusing rm -rf on LIVE_RECORD_DIR with a '..' path segment: '$$LRD_ORIG'" >&2; exit 2 ;; \
	esac; \
	LRD_CHECK="$$LRD"; \
	if [ -d "$$LRD" ]; then LRD_CHECK="$$(cd "$$LRD" && pwd -P)"; fi; \
	case "$$LRD_CHECK" in \
	  "/") echo "ERROR: refusing rm -rf on LIVE_RECORD_DIR='$$LRD_ORIG' — it canonicalizes to the filesystem root" >&2; exit 2 ;; \
	esac; \
	case "$$(pwd -P)/" in \
	  "$$LRD_CHECK"/*) echo "ERROR: refusing rm -rf on LIVE_RECORD_DIR='$$LRD_ORIG' — it is the repo checkout or one of its ancestors" >&2; exit 2 ;; \
	esac; \
	rm -rf -- "$$LRD"
	@echo "==> conformance-canary: production BC5 pass"
	@# BASECAMP_BACKEND=bc5 is passed as a sub-make command-line variable (not a
	@# recipe-shell env prefix): a caller-supplied `make BASECAMP_BACKEND=bc4
	@# conformance-canary` would otherwise propagate and override an env prefix,
	@# capturing production traffic under the wrong label. A command-line variable
	@# on the recursive make wins over that inherited override.
	@LRD="$${LIVE_RECORD_DIR:-tmp/live-canary}"; \
	BASECAMP_LIVE=1 LIVE_RECORD_DIR="$$LRD" $(MAKE) BASECAMP_BACKEND=bc5 conformance-live

#------------------------------------------------------------------------------
# Kotlin SDK targets
#------------------------------------------------------------------------------

.PHONY: kt-generate-services kt-build kt-test kt-check kt-check-drift kt-check-generated-drift kt-clean gradle-stop

# Generate Kotlin services from OpenAPI
kt-generate-services:
	@echo "==> Generating Kotlin services..."
	cd kotlin && ./gradlew :generator:run --args="--openapi ../openapi.json --behavior ../behavior-model.json --output sdk/src/commonMain/kotlin/com/basecamp/sdk/generated"

# Build Kotlin SDK
kt-build:
	@echo "==> Building Kotlin SDK..."
	cd kotlin && ./gradlew :basecamp-sdk:build :basecamp-sdk-cio:build

# Run Kotlin tests
#
# :generator:test covers the emitters themselves — notably the append-only
# constructor-order rule for options classes, which the generated output alone
# cannot demonstrate.
#
# ORDER-ONLY EDGE: middle of the kotlin/ chain
# conformance-runner-tests-kotlin -> kt-test -> conformance-kotlin (#674);
# rationale at smithy-mapper-test. The chain runs cheapest-first so the target
# CI drives through make — conformance-runner-tests-kotlin, at the head — gains
# no prerequisite at all, and so the common developer target `make kt-check`
# absorbs only :conformance:test rather than the whole conformance run.
kt-test: | conformance-runner-tests-kotlin
	@echo "==> Running Kotlin tests..."
	cd kotlin && ./gradlew :basecamp-sdk:check :basecamp-sdk-cio:check :generator:test

# Run all Kotlin checks
kt-check: kt-test kt-test-verb-refusal
	@echo "==> Kotlin SDK checks passed"

# Check for drift between generated Kotlin services and OpenAPI spec.
#
# NOTE: this is an operation-level *coverage* check (operationId sets match),
# NOT a regenerate-and-diff freshness gate like check-{python,ruby,typescript}-
# service-drift.sh or check-go-generated-drift.sh. It stays in the default
# `make check` because it is fast (jq/grep, no JVM). The authoritative
# regenerate-and-diff freshness gate is kt-check-generated-drift below.
kt-check-drift:
	@echo "==> Checking Kotlin service drift..."
	@./scripts/check-kotlin-service-drift.sh

# Regenerate-and-diff freshness gate for the whole generated Kotlin tree — the
# Kotlin sibling of check-{python,ruby,swift,typescript}-service-drift.sh and
# check-go-generated-drift.sh, completing 6-SDK parity. Non-mutating: it
# regenerates into a temp dir and diffs, so it detects both missing and extra
# files. Deliberately NOT part of the default `make check`: a `:generator:run`
# is a heavy JVM/Gradle-daemon startup, so it runs as its own target and in CI
# (the test-kotlin job's "Check generated code drift" step) rather than adding
# seconds of local latency to every `make check`.
kt-check-generated-drift:
	@echo "==> Checking Kotlin generated drift (regenerate-and-diff)..."
	@./scripts/check-kotlin-generated-drift.sh

# Clean Kotlin build artifacts
kt-clean:
	@echo "==> Cleaning Kotlin SDK..."
	cd kotlin && ./gradlew clean

# Stop any lingering Gradle daemons
gradle-stop:
	-cd kotlin && ./gradlew --stop
	-cd spec/smithy-bare-arrays && ./gradlew --stop

#------------------------------------------------------------------------------
# Swift SDK targets (delegates to swift/Makefile)
#------------------------------------------------------------------------------

HAS_SWIFT := $(shell command -v swift 2>/dev/null)
IS_MACOS  := $(filter Darwin,$(shell uname -s))

.PHONY: swift-build swift-test swift-check swift-check-drift swift-clean swift-generate swift-size-check

# Build Swift SDK (macOS only — SDK requires Apple platforms)
swift-build:
ifdef IS_MACOS
	@$(MAKE) -C swift build
else
	@echo "SKIP: swift-build (macOS only)"
endif

# Run Swift tests (macOS only)
swift-test:
ifdef IS_MACOS
	@$(MAKE) -C swift test
else
	@echo "SKIP: swift-test (macOS only)"
endif

# Run all Swift checks (macOS only)
#
# The compiled-refusal gate comes in as a PREREQUISITE rather than a repeated
# recipe. Inlining it meant two wiring paths for one command that could drift
# apart, and `make swift-check swift-test-verb-refusal` ran the harness twice —
# make deduplicates a prerequisite within one invocation, a second copy of the
# recipe it cannot.
swift-check: swift-test-verb-refusal
ifdef IS_MACOS
	@$(MAKE) -C swift check
else
	@echo "SKIP: swift-check (macOS only)"
endif

# Run Swift conformance tests (macOS only — the SDK requires Apple platforms).
# Defined here rather than in the conformance section so the IS_MACOS ifdef
# parses after the variable is defined above.
#
# The macOS gate bounds the case census (#602) too, and the bound is worth
# naming: every runner asserts that passed+failed+skipped equals the non-live
# case count in conformance/tests, but on Linux this recipe prints SKIP and
# Swift's copy of that assertion never runs. A green Linux `make` is six-runner
# census coverage, not seven. CI closes it by running test-swift on macos-15;
# nothing closes it for a Linux developer.
conformance-swift:
ifdef IS_MACOS
	@echo "==> Running Swift conformance tests..."
	cd conformance/runner/swift && swift run ConformanceRunner
else
	@echo "SKIP: conformance-swift (macOS only)"
endif

# Is any conformance fixture case executed by NOTHING? (#602)
#
# Each runner's own case census (#742) answers a narrower question: "did THIS
# runner account for every case". A case every runner deliberately excludes
# leaves all seven censuses green, because each one counted its own skip. Only a
# comparison ACROSS runners can see it, and that needs all seven exclusion
# manifests, which a conformance run produces.
#
# FULL mode is macOS-only, and the reason is the same ifdef as conformance-swift
# directly above: on Linux `make conformance` produces six manifests and never
# a seventh, so the all-seven claim cannot be made there at all. Requiring seven and
# failing on absence is the whole point — a missing manifest must never read as
# "that runner executed everything", which is precisely what would make an
# all-seven case invisible.
#
# On Linux it runs in PARTIAL mode instead: it reports a case excluded by every
# VISIBLE runner as a warning and exits 0. That is deliberately not a failure —
# six-of-seven is not the all-seven claim, Swift may well execute the case, and a
# warning cannot produce a false failure. A Linux developer gets the signal
# without the gate being able to lie.
#
# CI closes the gap properly: the fan-in job collects the Linux six and the
# macOS one as artifacts and runs FULL mode over all seven.
#
# The self-test runs after the live check for the reason it exists: maximum
# overlap today is 2 of 7 (#596 narrowed it), so a live run proves only that the
# gate can say yes. The state it exists to reject cannot be produced by any
# committed fixture.
# Depends on `conformance`, and freshness is guaranteed by
# `conformance-manifests-reset` below rather than by this edge alone.
#
# The edge on its own is not enough, and the gap is exactly the kind this gate
# exists to catch: on Linux `conformance-swift` is a no-op, so a `swift.json`
# left by an earlier macOS run over the same checkout SURVIVES while the other
# six are refreshed. The gate then sees seven manifests, stops treating the run
# as partial, and compares six current exclusion sets against a stale seventh —
# missing a newly all-excluded case, or failing on an exclusion Swift no longer
# has. Both PR bots found it; it is silent-wrong, the worst shape for a gate
# whose whole claim is about what the runners actually did.
#
# CI does not depend on the reset: freshness there comes from each manifest
# being uploaded by the very job that produced it.
check-fixture-execution: conformance
ifdef IS_MACOS
	@echo "==> Checking no fixture case is executed by nothing (all seven runners)..."
	@ruby scripts/check-fixture-execution.rb
else
	@echo "==> Checking fixture execution (partial: Swift's manifest is macOS-only)..."
	@ruby scripts/check-fixture-execution.rb --partial
endif
	@echo "==> Self-testing the fixture-execution gate's rejections..."
	@ruby scripts/test-check-fixture-execution.rb

# Unit-test the Swift runner's own assertion helpers (macOS only). Same reason
# as the other six: the bounds branches never execute against a fixture that
# passes, so a vacuous assertion survives a fully green conformance run.
# Reached from conformance-runner-tests, which is platform-agnostic and defers
# the gate to this target. `swift test` discovers the whole Tests/ tree — no
# file is named here (#572).
conformance-runner-tests-swift:
ifdef IS_MACOS
	@echo "==> Running Swift conformance runner unit tests..."
	cd conformance/runner/swift && swift test
else
	@echo "SKIP: conformance-runner-tests-swift (macOS only)"
endif

# Regenerate Swift SDK services from OpenAPI spec (needs swift on any platform)
swift-generate:
ifdef HAS_SWIFT
	@$(MAKE) -C swift generate
else
	$(error swift is required for swift-generate but was not found)
endif

# Check committed generated Swift is current (needs swift on any platform, NOT
# just macOS — generation only needs the toolchain, unlike swift-check's
# build/test which require Apple platforms). Non-mutating regenerate + diff.
# The compiled-refusal gate for Swift, and the single wiring for it: swift-check
# takes it as a prerequisite rather than repeating the recipe, so there is one
# conditional to keep correct instead of two that can drift.
#
# HAS_SWIFT-gated, because a direct `make swift-test-verb-refusal` on a host
# without the toolchain should skip like every other Swift target here rather
# than fail. Defined in THIS section because HAS_SWIFT is assigned above it —
# placed with the other *-test-verb-refusal targets the ifdef read as undefined
# and skipped even where Swift was installed, which is the silent-skip this
# repository has been bitten by before, and worse than failing.
swift-test-verb-refusal:
ifdef HAS_SWIFT
	@./scripts/test-compiled-generator-refusal swift
else
	@echo "SKIP: swift-test-verb-refusal (swift toolchain not found)"
endif

# Linked size of a one-operation iOS app against swift/SizeBudget/budget.json:
# fails when a change grows what every app links (BasecampSDKCore). macOS with
# Xcode only; CI runs it in the Swift job.
# The judging half runs everywhere: its self-test needs no Xcode.
swift-size-check:
	@ruby ./scripts/test-swift-size-verdict.rb
ifdef IS_MACOS
	@./scripts/check-swift-size-budget
else
	@echo "SKIP: swift-size-check (macOS only)"
endif

swift-check-drift:
ifdef HAS_SWIFT
	@echo "==> Checking Swift service drift..."
	@./scripts/check-swift-service-drift.sh
else
	@echo "SKIP: swift-check-drift (swift toolchain not found)"
endif

# Clean Swift build artifacts
swift-clean:
ifdef HAS_SWIFT
	@$(MAKE) -C swift clean
else
	rm -rf swift/.build
endif

#------------------------------------------------------------------------------
# GitHub Actions lint targets
#------------------------------------------------------------------------------

.PHONY: lint-actions

# Lint GitHub Actions workflows (requires actionlint + zizmor)
lint-actions:
	@command -v actionlint >/dev/null || (echo "Install actionlint: go install github.com/rhysd/actionlint/cmd/actionlint@latest" && exit 1)
	@command -v zizmor >/dev/null || (echo "Install zizmor: https://docs.zizmor.sh/installation/" && exit 1)
	actionlint
	zizmor .

#------------------------------------------------------------------------------
# Setup & tool installation
#------------------------------------------------------------------------------

.PHONY: setup tools

# One-command setup for a fresh clone: install runtimes + dev tools
setup:
	@command -v mise >/dev/null 2>&1 || { echo "ERROR: mise not found. Install: https://mise.jdx.dev"; exit 1; }
	mise install
	mise exec -- $(MAKE) tools

# Pinned tool versions — update these when bumping tools
SMITHY_CLI_VERSION    := 1.68.0
# golangci-lint tracks `latest`, as CI's golangci-lint-action does; rerun
# `make tools` to catch up after a release.
GOLANGCI_LINT_VERSION := latest
ACTIONLINT_VERSION    := v1.7.11

# Install development tools and prerequisites
tools:
	@echo "==> Installing Smithy CLI..."
	@command -v smithy >/dev/null 2>&1 || { \
		if command -v brew >/dev/null 2>&1; then brew tap smithy-lang/tap && brew install smithy-cli; \
		elif [ "$$(uname -s)" = "Linux" ]; then \
			command -v curl >/dev/null 2>&1 || { echo "ERROR: curl is required"; exit 1; }; \
			command -v unzip >/dev/null 2>&1 || { echo "ERROR: unzip is required"; exit 1; }; \
			ARCH=$$(uname -m); \
			case "$$ARCH" in x86_64) SUFFIX=linux-x86_64;; aarch64) SUFFIX=linux-aarch64;; *) echo "Unsupported arch: $$ARCH" && exit 1;; esac; \
			TMPDIR=$$(mktemp -d) && \
			trap 'rm -rf "$$TMPDIR"' EXIT && \
			echo "Downloading smithy-cli-$$SUFFIX..." && \
			curl -fsSL "https://github.com/smithy-lang/smithy/releases/download/$(SMITHY_CLI_VERSION)/smithy-cli-$$SUFFIX.zip" -o "$$TMPDIR/smithy.zip" && \
			unzip -qo "$$TMPDIR/smithy.zip" -d "$$TMPDIR" && \
			sudo "$$TMPDIR/smithy-cli-$$SUFFIX/install"; \
		else echo "Install Smithy CLI: https://smithy.io/2.0/guides/smithy-cli/cli_installation.html" && exit 1; \
		fi; \
	}
	@echo "==> Installing Go tools..."
	@command -v go >/dev/null 2>&1 || { echo "ERROR: go not found. Run 'make setup' or install Go first."; exit 1; }
	go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@$(GOLANGCI_LINT_VERSION)
	go install github.com/rhysd/actionlint/cmd/actionlint@$(ACTIONLINT_VERSION)
	@command -v zizmor >/dev/null 2>&1 || { \
		echo "==> Installing zizmor..."; \
		if command -v brew >/dev/null 2>&1; then brew install zizmor; \
		elif command -v pacman >/dev/null 2>&1; then sudo pacman -S --noconfirm zizmor; \
		elif command -v pip3 >/dev/null 2>&1; then pip3 install zizmor; \
		else echo "Install zizmor: https://docs.zizmor.sh/installation/" && exit 1; \
		fi; \
	}
	@command -v jq >/dev/null 2>&1 || { \
		echo "==> Installing jq..."; \
		if command -v brew >/dev/null 2>&1; then brew install jq; \
		elif command -v pacman >/dev/null 2>&1; then sudo pacman -S --noconfirm jq; \
		elif command -v apt-get >/dev/null 2>&1; then sudo apt-get install -y jq; \
		else echo "ERROR: jq is required. Install via your package manager." && exit 1; \
		fi; \
	}
	@command -v node >/dev/null 2>&1 || echo "NOTE: node/npm is required for the TypeScript SDK"
	@command -v ruby >/dev/null 2>&1 || echo "NOTE: ruby/bundler is required for the Ruby SDK"
	@command -v swift >/dev/null 2>&1 || echo "NOTE: swift is optional (macOS: xcode-select --install, Arch: yay -S swift-bin)"
	@echo "==> Done"

#------------------------------------------------------------------------------
# Spec-shape lints
#------------------------------------------------------------------------------

.PHONY: check-links check-gradle-serialization test-check-gradle-serialization check-required-tags test-check-required-tags check-bucket-flat-parity check-service-inventory-parity test-check-service-inventory-parity check-internal-visibility test-check-internal-visibility check-operation-assignment-parity test-check-operation-assignment-parity validate-api-gaps check-deprecation-parity kt-check-optional-arrays-and-scalars go-check-optional-pointers test-enhance-request-reachability check-fixture-coverage check-idempotency-parity check-write-semantics-parity check-retry-metadata-parity check-runner-test-reachability check-fixture-execution check-replay-decoder-parity check-readme-env-vars test-check-readme-env-vars check-orphaned-doc-comments test-check-orphaned-doc-comments lint-npm-lockfile-writes test-lint-npm-lockfile-writes test-assert-sdk-built test-assert-lockfiles-unchanged check-projected-examples test-generator-verb-inversion test-deprecated-alias-refusal check-open-enum-readers openapi-consumers

# Prove an operation on a verb the SDKs do not generate can never vanish. Each
# generator used to find operations by iterating its own five-verb list, so an
# operation on any other method was dropped from every SDK in silence (#925);
# they now read a path item by excluding its closed set of non-operation fields
# and refuse what they cannot emit, by name. The live generators only ever see
# openapi.json's four verbs, so this drives them with crafted specs — HEAD, 3.2's
# `query`, an unreadable field, a $ref path item — across Ruby, Python and the jq
# route generator. Stdlib toolchains only, so it belongs in the spec-gates CI job.
test-generator-verb-inversion:
	@ruby ./scripts/test-generator-verb-inversion.rb

# Prove a deprecated alias a generator cannot place fails the run by name (#955):
# an alias of an enum, of a missing schema, of another alias, or named like a
# type the generator already emits. openapi.json carries one alias every
# generator can place, so the drift checks never see these. Drives Go's jq
# post-pass and the Ruby and Python type generators; the compiled four are rows
# of scripts/test-compiled-generator-refusal. Stdlib toolchains only.
test-deprecated-alias-refusal:
	@ruby ./scripts/test-deprecated-alias-refusal.rb

# Fail closed if any operation in openapi.json carries other than exactly one
# tag. catalog.Load groups operations into MCP domain tools by tag and the SDK
# generators route service grouping off tags[0]; an untagged operation is
# silently dropped or folded into an unrelated domain (#878, #898). Reads only
# the committed openapi.json — bash/ruby, no toolchain — so it belongs in the
# spec-gates CI job beside kt-check-drift.
check-required-tags:
	@echo "==> Checking every operation carries exactly one tag..."
	@ruby ./scripts/check-required-tags.rb

# Drive that gate from outside with crafted openapi documents. Its live run only
# ever exercises the all-tagged PASSING case, so nothing there proves it rejects
# an untagged, empty-tagged, multi-tagged, or empty spec; this asserts each.
test-check-required-tags:
	@ruby ./scripts/test-check-required-tags.rb

# Verify every bucket-scoped GET list operation has a flat-path counterpart
# (or is justified in spec/bucket-scoped-allowlist.txt). Cross-project SDK
# consumers shouldn't need to enumerate projects to reach account-wide data.
check-bucket-flat-parity:
	@./scripts/check-bucket-flat-parity.sh

# Verify the seven SDKs agree on WHICH services exist. The service split is one
# mapping hand-transcribed into five generator configs, and every per-SDK
# check-*-service-drift script validates ONE SDK against ITS OWN generator and
# config — the TypeScript/Ruby/Python/Swift ones by regenerate-and-diff (which
# does see service filenames), Kotlin's fast one by operationId. What none of
# them can do is look at another SDK. So a service added to three tables and
# forgotten in the other two is invisible to all of them: each SDK is faithful to
# its own table and the tables disagree. This is the cross-SDK axis, not a
# freshness check, and it does not replace them. It reads what the generators
# EMITTED rather than reimplementing the mapping, which is what keeps it from
# being a sixth copy. Committed generated files only, so no toolchain: it belongs
# in the spec-gates CI job beside kt-check-drift.
check-service-inventory-parity:
	@echo "==> Checking cross-SDK service inventory parity..."
	@./scripts/check-service-inventory-parity

# Drive that gate from outside with synthetic repository trees. Its live run only
# ever exercises the PASSING case, so nothing there proves it rejects anything.
# Each case builds all eight renderings in a tmpdir by inverting the gate's own
# normalization, then mutates one; the tracked tree is never written to.
test-check-service-inventory-parity:
	@ruby ./scripts/test-check-service-inventory-parity.rb

# Internal operations (x-basecamp-visibility: internal, SPEC.md section 5) stay
# in the Internal service. The six generators refuse a misplaced one themselves;
# this covers openapi.json's tags and Go's hand-written wrappers, which no
# generator writes. Committed files only, so it runs in the spec-gates CI job.
check-internal-visibility:
	@echo "==> Checking internal operation visibility..."
	@./scripts/check-internal-visibility

# Drive that gate with mutated copies of openapi.json and go/pkg/basecamp, one
# leak per case, so a gate that stopped rejecting anything cannot stay green.
test-check-internal-visibility:
	@ruby ./scripts/test-check-internal-visibility.rb

# The sibling of the two targets above, and a DIFFERENT QUESTION: not which
# services exist, but which service each OPERATION hangs off. If one generator
# routes an operation to a different but ALREADY-EXISTING service, the service
# name union is unchanged (so the gate above sees nothing), the global operationId
# set is unchanged (so every per-SDK check-*-service-drift sees nothing), and the
# SDK compiles with its tests exercising the method wherever it now lives. Five
# SDKs then expose account.cardTables.get and one exposes account.cards.get, both
# "present". Keyed on (method, path) rather than operationId because Ruby carries
# operationId on reads only. Go is out of scope: it has no split table to
# disagree with, and 27 of its operationIds are deliberately assigned elsewhere.
check-operation-assignment-parity:
	@echo "==> Checking cross-SDK operation assignment parity..."
	@./scripts/check-operation-assignment-parity

# Drive that gate from outside with synthetic repository trees, same shape as the
# self-test above. Its live run only ever exercises the PASSING case. The roster
# is scraped from openapi.json and the real Swift services rather than written
# down, and the builder rotates through every request helper the gate declares a
# pattern for, so a dead pattern fails the positive control.
test-check-operation-assignment-parity:
	@ruby ./scripts/test-check-operation-assignment-parity.rb

# Verify @deprecated propagates to all six SDKs in the right signal class
# (compiler=Kotlin; editor=TS/Go; doc-only=Ruby/Python/Swift), that the clean
# controls stay unmarked, and that no doubled "Deprecated: Deprecated:" slips in.
# Depends on rb-build: the Ruby YARD-registry sub-check runs `bundle exec`, so
# the gems (YARD) must be installed first — otherwise a direct invocation or a
# parallel `make -j check` that schedules this before rb-check would fail on a
# clean checkout.
check-deprecation-parity: rb-build
	@./scripts/check-deprecation-parity

# Hold SPEC.md §24's link invariants over openapi.json.
check-links:
	@ruby scripts/check-links.rb

# Validate spec/api-gaps/ entry frontmatter, required body sections, and allowlist.
validate-api-gaps:
	@./scripts/validate-api-gaps.sh

# Open enums (SPEC.md §10): openapi.json writes each as anyOf [known values,
# string] so third-party generators admit a new value, and every generator
# here reads it back through one collapse step. This holds each collapse to the
# shared contract (openapi-consumers/open-enum-collapse.json) and every reader
# of an `enum` key to a stated classification (open-enum-readers.json).
check-open-enum-readers:
	@ruby ./scripts/check-open-enum-readers.rb
	@ruby ./scripts/test-check-open-enum-readers.rb
	@./scripts/test-collapse-open-enums

# Generate from openapi.json with mainstream third-party generators at pinned
# versions (swift-openapi-generator, fabrikt, openapi-generator TypeScript and
# Go) and compile the result; see openapi-consumers/README.md. Not part of
# `check`: it downloads the tools and builds four toolchains' worth of code,
# so CI runs it as its own jobs.
openapi-consumers:
	@./openapi-consumers/run all

# Fixture-completeness guard: every spec/fixtures/manifest.yaml target validates
# against its schema (required-field presence + type/nullability), every covered
# schema keeps a concrete active representative, and every rich-text emitter is
# accounted for — so a new required field on a covered schema is forced into a
# fixture. Reuses the conformance schema-walker. The self-test asserts the guard
# rejects each crafted failure mode (the live check only exercises the valid set).
check-fixture-coverage:
	@./scripts/check-fixture-coverage.sh
	@ruby ./scripts/test-check-fixture-coverage.rb

# Projected-example guard: every example openapi.json publishes must satisfy
# the schema it sits under IN THE PROJECTION. `smithy validate` checks
# `@examples` against the Smithy model, where a member that `jsonAdd` later
# appends to a schema's `required` array is still natively optional — so a
# projection-added required field can go missing from a published example
# with every other gate green. That shipped in #637 and a bot reviewer, not
# CI, caught it (#638). Reuses scripts/schema_instance_validator.rb, the same
# composition-aware walk check-fixture-coverage uses. The self-test asserts
# the gate rejects each crafted failure mode; the live check above only ever
# exercises the valid spec.
check-projected-examples:
	@ruby ./scripts/check-projected-examples.rb
	@ruby ./scripts/test-check-projected-examples.rb

# Presence contract for generated Kotlin ARRAY and PRIMITIVE SCALAR properties:
# optional -> `T? = null`, required -> `T`, required-and-nullable -> `T?` with no
# default, and no zero-value sentinel defaults (`= emptyList()`, `= 0`, `= false`,
# `= ""`). Pins the Kotlin scalar fix (#424) and optional-array fix (#433).
# Instant, CalendarDate and open-enum value classes are in scope too (a value
# class can't sentinel absence either); object/$ref properties stay out.
kt-check-optional-arrays-and-scalars:
	@./scripts/check-kotlin-optional-arrays-and-scalars.sh

# Verify every optional (omitempty) field in the generated Go client can
# represent absence: pointer, slice, map, or interface — no value-typed
# zero-value sentinels (SPEC.md §10). No waiver list; the type classifier is
# the policy. Pins the #436 fix.
go-check-optional-pointers:
	@./scripts/check-go-optional-pointers

# Drive the enhancer from outside with synthetic specs whose correct answer is
# known independently: direct, one-hop, two-hop, and unused request-body
# components. The enhancer's own self-check computes the same closure it
# validates, so it cannot catch a bug in that closure — this can.
test-enhance-request-reachability:
	@./scripts/test-enhance-request-reachability

# Verify idempotency classification is identical across all six SDKs and matches
# behavior-model.json (the naturally-idempotent mutations; Go additionally folds
# in the read-only ops). Bash+jq — runs anywhere, enforced in CI.
check-idempotency-parity:
	@./scripts/check-idempotency-parity

# Verify every x-basecamp-write-semantics extension in openapi.json equals the
# matching `write` clause in behavior-model.json, both directions. The two come
# from different tools, and generate-behavior-model builds its clause key by
# key, so a trait field it was never taught about is dropped silently. Bash+jq.
check-write-semantics-parity:
	@echo "==> Checking write-semantics parity..."
	@./scripts/check-write-semantics-parity

# Verify every SDK's emitted per-operation retry metadata equals
# behavior-model.json, and that each SDK still consumes the fields it claims to.
# Python3 — runs anywhere, enforced in CI (test-go job).
check-retry-metadata-parity:
	@python3 ./scripts/check-retry-metadata-parity.py

# Verify every conformance-runner test file is actually reachable from the
# discovery its language's `conformance-runner-tests-*` recipe performs, and
# that no recipe (Makefile or CI) names an individual test file. #572: two
# replay-runner suites sat in the tree for months executed by nothing because
# the recipes enumerated filenames. Bash+grep — runs anywhere, enforced in CI.
check-runner-test-reachability:
	@./scripts/check-runner-test-reachability

# Verify every live operation in conformance/tests/live-my-surface.json has a
# decoder in all five dispatch tables (TS LIVE_OPERATIONS plus the four replay
# runners). The runners' own coverage gates only fire during a live canary, and
# that canary skips whenever its secrets are unset — which is how four tables
# sat 20 operations behind the fixture with CI green (#553). Bash+jq, 0.3s.
check-replay-decoder-parity:
	@./scripts/check-replay-decoder-parity

# Verify the README environment-variable tables against the SDK sources, both
# directions: nothing documented that isn't read, nothing read that isn't
# documented. Nothing here is generated, so prose drift is otherwise silent —
# a phantom BASECAMP_ACCOUNT_ID row and an XDG_CACHE_HOME credited to Ruby both
# shipped. Python3 — runs anywhere, enforced in CI (spec-gates job).
check-readme-env-vars:
	@python3 ./scripts/check-readme-env-vars.py

# Drive that gate from outside with synthetic repos whose correct answer is
# known: single- and double-quoted reads, doc-comment examples, test source
# sets, and a checkout nested under a directory named Tests. Its failure mode is
# silent — a read pattern that misses reports "nothing reads this", which looks
# like a README bug rather than a gate bug — so it needs its own tests.
test-check-readme-env-vars:
	@python3 ./scripts/test-check-readme-env-vars.py

# Refuse a doc comment that documents nothing because another doc comment
# follows it. Eleven instances across Kotlin, TypeScript and (in scope, clean
# today) Java, two of them written by an emitter and so unfixable in the output.
# Nothing else here can see the shape: it compiles, it lints, and the prose
# reads as documentation of whatever is below it. It also reports what it cannot
# lex rather than reporting clean, because a gate whose failure mode is silent
# passing is worse than no gate.
# Python3 — runs anywhere, enforced in CI (spec-gates).
check-orphaned-doc-comments:
	@python3 ./scripts/check-orphaned-doc-comments.py

# The run above only exercises a CLEAN tree, which proves the gate can say yes
# and nothing about whether it can say no. This drives both directions through
# synthetic trees. Refusals: the one-line-follower and blank-line spellings two
# hand sweeps missed, plus every defect review found in the gate itself — a
# literal closed in the wrong place, a form the scanner did not know was a form
# (three shapes of regex literal), a language left out, and the false positives
# that are the direction which gets a gate deleted. Acceptances: `/*` banners,
# empty comments, a `/**` written inside a string or a template literal, CRLF,
# and a block that closes mid-line. Every case was checked to flip when the rule
# it guards is removed — one early case did not, and guarded nothing.
test-check-orphaned-doc-comments:
	@python3 ./scripts/test-check-orphaned-doc-comments.py

# Best-effort DIAGNOSTIC, not the guarantee: which npm invocations could write a
# lockfile? It prints and exits 0. The guarantee is assert-lockfiles-unchanged,
# which compares the bytes of every manifest before and after — here and at the
# end of every CI job — and cannot be out-spelled because it reads no source.
#
# Review drove this parser through eleven spellings and each round found the next;
# separating code from data is shell parsing and this is not a shell. As a gate
# that shipped silent holes. As a message it is worth keeping: it names the file,
# line and reason at the commit that reintroduces a writer, which the byte
# comparison cannot do — and today would not even notice, since the committed
# lockfile is a fixed point under every npm in play. `npm install`
# writes package-lock.json back, and *what* it writes depends on the npm version
# running it, not the platform — npm >= 11.11.0 records a `libc` array on
# Linux-only optional dependencies and every npm below that drops it (bisected:
# 11.10.0 none, 11.11.0 eighteen). The pinned toolchain (10.9.8), CI's node 24
# npm (11.5.1), and Dependabot's npm (11.19.x) straddle that
# threshold, so a single `npm install` in a lifecycle script made the lockfile
# oscillate by whoever ran it last (#612). `npm ci` installs from the lockfile
# without writing it, and fails loudly on the package.json drift `npm install`
# would have absorbed silently.
#
# An ALLOWLIST of permitted invocations, not a denylist of writers: npm accepts
# any unambiguous prefix (`npm in`, `npm ins`) and tolerates flags before the
# subcommand (`npm --prefix ../x install`), so a denylist cannot enumerate the
# writers. Covers package.json lifecycle scripts, Makefile recipes, and
# scripts/, exempting the one deliberate writer (scripts/bump-version.sh).
# Bash+jq, static, ~0.6s: the parser runs in-process and only on lines that
# mention npm, because a subshell per tracked line cost 234s.
lint-npm-lockfile-writes:
	@./scripts/lint-npm-lockfile-writes

# Drive that gate from outside with synthetic repos whose correct answer is
# known. Its live run only ever exercises the passing case, so nothing there
# proves it rejects anything — and its first cut was a denylist that four
# ordinary spellings walked straight through (`npm in`, `npm ins`,
# `npm --prefix <path> install`, `npm --prefix=<path> install`). Those four are
# pinned here, alongside the deliberate bump-version.sh exemption and a control
# proving the same content is rejected under any other name.
test-lint-npm-lockfile-writes:
	@./scripts/test-lint-npm-lockfile-writes

# Assert `make -j` cannot schedule two Gradle builds in one project directory
# (#674). Reads make's own parsed database, so it sees the order-only edges as
# make does, and it fails on a SIXTH Gradle-backed target added to check-targets
# without one — not just on the three edges that exist today. It follows a
# recipe ONE level into a shell script under scripts/, which is how it sees
# kt-check-generated-drift.
#
# Read its output as scoped: a pass means "no collision in the shapes this gate
# can parse", not "no collision exists". The script header lists what it can and
# cannot see, and names the two instruments to switch to — one sanctioned Gradle
# entry point, or a gradlew shim recording (dir, start, end) under `make -j` —
# if a further parsing variation ever turns up. The answer then is not a sixth
# matcher.
check-gradle-serialization:
	@echo "==> Checking Gradle target serialization..."
	@ruby ./scripts/check-gradle-serialization.rb

# Prove that gate is not vacuous. Its live run only ever sees a chained
# Makefile; this drives it at mutated copies (one edge deleted, then an
# unchained new target) and asserts each verdict, including that a Gradle target
# alone in its own project directory is NOT reported.
test-check-gradle-serialization:
	@ruby ./scripts/test-check-gradle-serialization.rb

# Drive conformance/runner/typescript/assert-sdk-built.mjs at synthetic SDK
# trees. That assertion is what stops a bare `npm test` in the runner from
# reporting green against a build that no longer matches src, and its live run
# only ever sees a fresh tree. Its first cut passed any existing dist/; its
# second compared only file mtimes and so passed a build whose source had been
# deleted — no surviving file records a deletion, only the parent directory's
# mtime does. Both are pinned here, along with add and rename. Needs node, so it
# rides in the TypeScript job rather than spec-gates.
test-assert-sdk-built:
	@./scripts/test-assert-sdk-built

# Prove the lockfile tripwire notices. Its live run in `check` only ever sees
# lockfiles that did not move, so nothing there shows it reacts when one does —
# and "cannot be argued out of noticing" is the whole claim. Includes writes made
# through `eval` and through a command held in a variable: spellings the static
# gate's parser cannot resolve, and does not need to, because this one reads
# bytes rather than text.
test-assert-lockfiles-unchanged:
	@./scripts/test-assert-lockfiles-unchanged

#------------------------------------------------------------------------------
# Combined targets
#------------------------------------------------------------------------------

.PHONY: generate check check-targets

# Regenerate every machine-derived artifact in the repo, in dependency order.
# Run after editing spec/basecamp.smithy or spec/api-provenance.json.
# Sequential phases via sub-makes so language generators don't run in
# parallel against a stale openapi.json under `make -j`.
#
# sync-api-version runs TWICE, and the second one is not redundant. It runs
# first inside smithy-build, where it must, because the API version it writes
# comes from the openapi.json that step just produced. But @service-count is
# derived from the GENERATED Kotlin and Swift accessor files, and those are
# regenerated below — so at smithy-build time the writer is reading the previous
# run's accessors. Adding a service and running `make generate` therefore left
# every @service-count span stating the old number, with nothing but a later
# `make check` to notice: a generation pipeline whose whole job is leaving the
# tree consistent, quietly leaving it stale. Found by Codex on #745.
#
# Re-running it after every generator is idempotent — it rewrites marked spans
# from sources that are now current, and writes nothing when they already match.
generate:
	@$(MAKE) smithy-build
	@$(MAKE) behavior-model url-routes resource-routes catalog provenance-sync
	@$(MAKE) ts-generate ts-generate-services \
	         rb-generate rb-generate-services \
	         py-generate \
	         kt-generate-services \
	         swift-generate \
	         rs-generate-services
	@$(MAKE) -C go generate
	@$(MAKE) sync-api-version mobile-reference
	@echo "==> Generation complete"

# Run all checks (Smithy + Go + TypeScript + Ruby + Kotlin + Swift + Python + Rust + Behavior Model + Conformance + Provenance + Actions lint)
#
# Wrapped rather than a bare dependency list so the lockfiles can be hashed
# before the checks and again after. lint-npm-lockfile-writes predicts that
# nothing here writes one; this observes it. The static gate names the file and
# line at the commit that introduces a writer, and works even where the write
# would be a no-op; this one cannot say what went wrong, only that something
# did — but no spelling, `eval` or delegation can talk it out of noticing.
#
# The snapshot path is allocated per invocation with mktemp and threaded through
# both calls: this repo is worked in from ~30 worktrees at once, and a path keyed
# only on the user let a concurrent run overwrite this one's baseline.
#
# --verify runs whether or not the checks passed, and the sub-make's exit status
# is preserved. A target that writes a lockfile and THEN fails is the case that
# most needs the diagnostic, and aborting the recipe on the first failure would
# have left the dirty tree unexplained.
check:
	@snap=$$(mktemp "$${TMPDIR:-/tmp}/basecamp-sdk-lockfiles.XXXXXX"); \
	 trap 'rm -f "$$snap"' EXIT; \
	 LOCKFILE_SNAPSHOT=$$snap ./scripts/assert-lockfiles-unchanged --record; \
	 rc=0; $(MAKE) check-targets || rc=$$?; \
	 if ! LOCKFILE_SNAPSHOT=$$snap ./scripts/assert-lockfiles-unchanged --verify; then \
	   if [ $$rc -eq 0 ]; then rc=1; fi; \
	 fi; \
	 if [ $$rc -ne 0 ]; then exit $$rc; fi; \
	 echo "==> All checks passed"

check-targets: check-links check-gradle-serialization test-check-gradle-serialization test-promote-migrating test-retry-transient test-gradle-cache-key test-approve-release lint-actions sync-spec-version-check smithy-check smithy-mapper-test behavior-model-check provenance-check sync-api-version-check doc-constants-check url-routes-check resource-routes-check test-check-resource-routes mobile-reference-check catalog-check bc3-route-parity test-bc3-route-parity go-check-drift go-check-wrapper-drift go-check-generated-drift check-grouped-client-coverage test-check-grouped-client-coverage auth-routable-check check-service-inventory-parity test-check-service-inventory-parity check-internal-visibility test-check-internal-visibility check-operation-assignment-parity test-check-operation-assignment-parity kt-check-drift swift-check-drift rs-check-drift go-check ts-check rb-check kt-check swift-check py-check rs-check check-required-tags test-check-required-tags check-bucket-flat-parity validate-api-gaps check-deprecation-parity check-fixture-coverage kt-check-optional-arrays-and-scalars go-check-optional-pointers test-enhance-request-reachability check-idempotency-parity check-write-semantics-parity check-retry-metadata-parity check-runner-test-reachability conformance check-fixture-execution check-replay-decoder-parity check-readme-env-vars test-check-readme-env-vars check-orphaned-doc-comments test-check-orphaned-doc-comments lint-npm-lockfile-writes test-lint-npm-lockfile-writes test-assert-sdk-built test-assert-lockfiles-unchanged check-projected-examples test-generator-verb-inversion test-deprecated-alias-refusal check-open-enum-readers
	@:

# Clean all build artifacts
clean: smithy-clean go-clean ts-clean rb-clean kt-clean swift-clean py-clean rs-clean

# Help
help:
	@echo "Basecamp SDK Makefile"
	@echo ""
	@echo "Smithy:"
	@echo "  smithy-validate  Validate Smithy spec syntax"
	@echo "  smithy-mapper    Build custom OpenAPI mapper JAR"
	@echo "  smithy-build     Build OpenAPI from Smithy (updates openapi.json)"
	@echo "  smithy-check     Verify openapi.json is up to date"
	@echo "  sync-spec-version        Sync Smithy service version from provenance"
	@echo "  sync-spec-version-check  Verify Smithy service version matches provenance"
	@echo "  smithy-clean     Remove Smithy build artifacts"
	@echo ""
	@echo "Behavior Model:"
	@echo "  behavior-model       Generate behavior-model.json from Smithy spec"
	@echo "  behavior-model-check Verify behavior-model.json is up to date"
	@echo ""
	@echo "URL Routes:"
	@echo "  url-routes           Generate url-routes.json from OpenAPI spec"
	@echo "  url-routes-check     Verify url-routes.json is up to date"
	@echo "  resource-routes      Generate the URL resolver's route table (spec/resource-routes.json)"
	@echo "  resource-routes-check  Verify the resolver's route table and its invariants"
	@echo "  mobile-reference     Generate kotlin/REFERENCE.md and swift/REFERENCE.md"
	@echo "  mobile-reference-check  Verify both reference pages are current"
	@echo "  url-pairs-check      Verify every documented bc3 URL shape has a resolver vector (needs BC3_REPO_PATH)"
	@echo "  catalog              Generate catalog.json (distilled embedded tool Catalog)"
	@echo "  catalog-check        Verify catalog.json is up to date"
	@echo ""
	@echo "Go SDK:"
	@echo "  go-test          Run Go tests"
	@echo "  go-lint          Run Go linter"
	@echo "  go-check         Run all Go checks"
	@echo "  go-check-drift           Check service layer drift vs generated client (operation-level)"
	@echo "  go-check-wrapper-drift   Check wrapper struct drift vs generated structs (field-level)"
	@echo "  check-grouped-client-coverage       Check every operation is accounted for on the grouped client"
	@echo "  test-check-grouped-client-coverage  Self-test that gate with adversarial inventories"
	@echo "  go-check-generated-drift Check generated client.gen.go is current (regenerate + diff)"
	@echo "  go-clean         Remove Go build artifacts"
	@echo "  go-clean-generated  Remove the tracked generated Go client (explicit opt-in)"
	@echo ""
	@echo "TypeScript SDK:"
	@echo "  ts-generate           Generate types and metadata from OpenAPI"
	@echo "  ts-generate-services  Generate service classes from OpenAPI"
	@echo "  ts-build              Build TypeScript SDK"
	@echo "  ts-test               Run TypeScript tests"
	@echo "  ts-typecheck          Run TypeScript type checking"
	@echo "  ts-check-drift        Check generated src/generated/ is current (regenerate + diff)"
	@echo "  ts-check              Run all TypeScript checks"
	@echo "  ts-clean              Remove TypeScript build artifacts"
	@echo ""
	@echo "Kotlin SDK:"
	@echo "  kt-generate-services Generate service classes from OpenAPI"
	@echo "  kt-build             Build Kotlin SDK"
	@echo "  kt-test              Run Kotlin tests"
	@echo "  kt-check             Run all Kotlin checks"
	@echo "  kt-check-drift       Check service drift vs OpenAPI spec (fast coverage)"
	@echo "  kt-check-generated-drift  Regenerate-and-diff freshness gate (heavy; CI + on demand)"
	@echo "  kt-clean             Remove Kotlin build artifacts"
	@echo "  gradle-stop          Stop any lingering Gradle daemons"
	@echo ""
	@echo "Swift SDK:"
	@echo "  swift-generate   Generate service classes from OpenAPI"
	@echo "  swift-build      Build Swift SDK"
	@echo "  swift-test       Run Swift tests"
	@echo "  swift-check      Run all Swift checks"
	@echo "  swift-check-drift  Check generated Swift is current (any OS with swift)"
	@echo "  swift-clean      Remove Swift build artifacts"
	@echo ""
	@echo "Conformance:"
	@echo "  conformance                Run all conformance tests"
	@echo "  conformance-go             Run Go conformance tests"
	@echo "  conformance-go-replay      Decode TS-captured wire snapshots through Go SDK"
	@echo "  conformance-kotlin         Run Kotlin conformance tests"
	@echo "  conformance-kotlin-replay  Decode TS-captured wire snapshots through Kotlin SDK"
	@echo "  conformance-typescript     Run TypeScript conformance tests"
	@echo "  conformance-typescript-live Run TypeScript live canary against a real backend"
	@echo "  conformance-ruby           Run Ruby conformance tests"
	@echo "  conformance-ruby-replay    Decode TS-captured wire snapshots through Ruby SDK"
	@echo "  conformance-python         Run Python conformance tests"
	@echo "  conformance-python-replay  Decode TS-captured wire snapshots through Python SDK"
	@echo "  conformance-swift          Run Swift conformance tests (macOS only)"
	@echo "  conformance-rust           Run Rust conformance tests"
	@echo "  conformance-runner-tests   Unit-test every runner's own assertion helpers"
	@echo "  conformance-runner-tests-<lang>  ...for one of go|python|ruby|kotlin|swift|rust"
	@echo "  conformance-build          Build Go conformance test runner"
	@echo "  oauth-fixtures-check       Validate OAuth discovery fixtures against their schema"
	@echo "  oauth-token-fixtures-check Validate OAuth token wire-behavior fixtures against their schema"
	@echo "  event-feed-fixtures-check Validate event-feed tier-2 scenario fixtures against their schema"
	@echo "  event-feed-digest-fixtures-check Validate event-feed srv2 digest vectors against their schema"
	@echo "  conformance-fixtures-check Validate conformance/tests fixtures against schema.json (and pin the search bodies to spec/fixtures)"
	@echo "  check-runner-test-reachability  Assert every runner test file is reachable from discovery"
	@echo "  check-replay-decoder-parity  Assert all five replay/dispatch tables cover the live fixture"
	@echo ""
	@echo "Ruby SDK:"
	@echo "  rb-generate          Generate types and metadata from OpenAPI"
	@echo "  rb-generate-services Generate service classes from OpenAPI"
	@echo "  rb-build             Build Ruby SDK (install deps)"
	@echo "  rb-test              Run Ruby tests (with coverage)"
	@echo "  rb-check-drift       Check generated metadata/types/services are current (regenerate + diff)"
	@echo "  rb-check             Run all Ruby checks"
	@echo "  rb-doc               Generate YARD documentation"
	@echo "  rb-clean             Remove Ruby build artifacts"
	@echo ""
	@echo "Python SDK:"
	@echo "  py-generate          Generate types and metadata from OpenAPI"
	@echo "  py-generate-services Generate service classes from OpenAPI"
	@echo "  py-build             Build Python SDK (install deps)"
	@echo "  py-test              Run Python tests"
	@echo "  py-check             Run all Python checks"
	@echo "  py-check-drift       Check service drift vs OpenAPI spec"
	@echo "  py-clean             Remove Python build artifacts"
	@echo ""
	@echo "Rust SDK:"
	@echo "  rs-generate-services          Regenerate src/generated from OpenAPI + behavior model"
	@echo "  rs-build             Build Rust SDK workspace"
	@echo "  rs-test              Run Rust tests (feature matrix + examples)"
	@echo "  rs-lint              rustfmt --check + clippy -D warnings"
	@echo "  rs-doc               Build crate docs with -D warnings"
	@echo "  rs-deny              cargo deny (advisories/licenses/bans, both workspaces)"
	@echo "  rs-check-drift       Check generated Rust is current (regenerate + diff)"
	@echo "  rs-publish-check     cargo publish --dry-run"
	@echo "  rs-check             Run all Rust checks (what CI runs on stable)"
	@echo "  rs-clean             Remove Rust build artifacts"
	@echo ""
	@echo "Provenance:"
	@echo "  provenance-sync  Copy provenance into Go package for go:embed"
	@echo "  provenance-check Verify Go embedded provenance is up to date"
	@echo "  sync-status      Show upstream changes since last spec sync"
	@echo ""
	@echo "Version & Release:"
	@echo "  bump VERSION=x.y.z       Bump SDK version across all languages"
	@echo "  sync-api-version         Sync API_VERSION from openapi.json"
	@echo "  sync-api-version-check   Verify API_VERSION constants are up to date"
	@echo "  doc-constants-check      Verify marked doc constants match their sources"
	@echo "  release VERSION=x.y.z    Tag and push a global release (triggers all SDK releases)"
	@echo ""
	@echo "GitHub Actions:"
	@echo "  lint-actions     Lint GitHub Actions workflows (actionlint + zizmor)"
	@echo ""
	@echo "Setup:"
	@echo "  setup            One-command setup (mise install + tools)"
	@echo "  tools            Install development tools (smithy, golangci-lint, actionlint, zizmor)"
	@echo ""
	@echo "Combined:"
	@echo "  generate         Regenerate every machine-derived artifact (Smithy + per-language SDKs + provenance)"
	@echo "  check            Run all checks (Smithy + behavior-model/drift + Go + TypeScript + Ruby + Swift + Kotlin + Python + Rust + Conformance + Provenance + API version sync + parity lint + api-gaps + fixture-coverage + kt-optional-arrays + Actions lint)"
	@echo "  clean            Remove all build artifacts"
	@echo "  help             Show this help"
