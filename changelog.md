# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

----

## [Unreleased]

## [2.0.1] => 2026-07-08

* Fix the bundles test pattern in the testbox browser.

## [2.0.0] => 2026-07-02

### BREAKING

* Rule matching is now deterministic: exact event-name keys are matched first (O(1) lookup), then regex pattern keys are tried in sorted order. Previously the match order depended on struct iteration order.
* Regex pattern keys now match the WHOLE event name (anchored `^...$`). A key like `posts` no longer substring-matches `posts.index`; write `posts\..*` for that. Exact keys never regex-match.
* Removed the undocumented `trail.pushEvent()` method (a misleadingly-named alias for `parent()` — it prepended, not appended). If you used it, rename the call to `trail.parent()`.
* Requires ColdBox 8.0+.

### Added

* **Multi-module breadcrumb contributions**: any module can declare a `breadcrumb-buddy` key in its own `ModuleConfig.cfc` settings with `events` and `aliases`. Breadcrumb-buddy discovers them automatically via a new `BreadcrumbRegistry` (lazy, load-order independent, kept in sync by a `postModuleLoad`/`postModuleUnload` interceptor). Precedence: runtime registrations > app config > module contributions (alphabetical); conflicts are logged.
* Runtime registration API: `breadcrumbs().register( event, rule )` and `breadcrumbs().registerAlias( alias, target )`.
* New `throwOnError` setting (default `false`): rule errors are always logged via LogBox; when `true` they are rethrown.
* Circular `trail.parent()` chains (A → B → A) are now detected and throw `BreadcrumbBuddy.CircularParentException` instead of recursing forever. With `throwOnError=false` the cycle is logged and the page keeps rendering.
* Test harness: `testmodule` sample module demonstrating module-contributed breadcrumbs, plus specs for the registry, matching semantics, error handling, and cycle guard.

### Fixed

* Rule errors no longer `writeDump()` into the page output; they are logged via LogBox.
* `box.json` boxlang scripts referenced a non-existent server file (`server-boxlang@1.json` → `server-boxlang-cfml@1.json`).
* TestBox runner port corrected to match the server configs (60299 → 60320).
* `server-lucee@6.json` module alias casing fixed for case-sensitive systems.
* Removed unused settings injection from `BreadcrumbTrail`.

## [1.0.0] => 2025-06-13

* Initial stable release.

## [0.1.0] => 2025-04-17

* First public beta release.


