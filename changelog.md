# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

----

## [Unreleased]

## [2.1.0] => 2026-07-11

### Added

* **Per-module settings.** A contributing module can now scope `view`, `viewModule` and `defaultEvent` to its own events, so a module (a CMS admin, say) can render its screens in its own template and give its own unmapped screens their own fallback — without changing anything for the host app. Previously a contribution could only carry `events` and `aliases`, so a module that needed its own template had no way to ask for one, and the only thing that worked was overwriting the app's global settings — which quietly broke the host's breadcrumbs.
* `viewModule` defaults to the contributing module's own name when a module declares a `view` and nothing else.
* **`modules` setting** for the app: `moduleSettings[ "breadcrumb-buddy" ].modules.<moduleName>` overrides `view` / `viewModule` / `defaultEvent` for a module you didn't write. Wins per key — the app always gets the last word.
* `BreadcrumbService.render()` accepts `view` and `viewModule` arguments to override the template for a single call.
* `BreadcrumbRegistry.getModuleSettings( eventName )` resolves the settings that apply to one event.

### Changed

* `BreadcrumbRegistry.getDefaultRule()` takes an optional `eventName`, so an unmapped module event can fall back to that module's own default. Called with no argument it uses the app's `defaultEvent`, exactly as before.
* Contributions are now validated. A module that declares `throwOnError` (app-scoped), or a key breadcrumb-buddy does not read, or an alias that is not prefixed with its own module name, gets a `logger.warn()` instead of silence. Nothing throws, and nothing that used to work stops working.

### Notes

* Not a breaking release. Everything is additive or an optional argument, and `view` / `viewModule` / `defaultEvent` were silently discarded from contributions before this version, so no existing module can have meant anything by them.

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


