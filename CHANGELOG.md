# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

----

## [Unreleased]

## [3.0.1] - 2026-12-24

### Fixed

* **Two pages rendered at the same moment could show each other's breadcrumbs on Adobe ColdFusion.** A rule is one closure that every request calls, and Adobe ColdFusion lets one call read another's arguments when two requests are inside the same closure together. A rule then pushed crumbs from another request's `prc`, onto another request's trail, or failed with "Variable TRAIL is undefined". On a site with event caching the wrong trail was cached and served to everyone. Rules now run one request at a time on Adobe ColdFusion, inside one lock per app, which also protects helper closures that rules share. A request that waits more than 5 seconds logs an error, as a failing rule does, and loses the crumbs of the rule it was waiting to run. Seen on Adobe ColdFusion 2023 and 2025. Lucee and BoxLang were not affected and are not locked.

## [3.0.0] - 2026-12-13

### BREAKING

* **A crumb pushed with no link now has an empty link.** `trail.push( "Name" )` and `trail.push( "Name", "" )` used to store the app's root address as the link, so nothing could tell "this crumb has no link" from "this crumb links to the home page". Templates and structured data had to guess by comparing each link with the app root, and a crumb that really linked home looked the same. The link is now stored exactly as given, and `len( crumb.link )` is the one test for it. What to check when you upgrade:
    * A rule that pushed a crumb with no link and relied on it linking to the home page must pass the link: `trail.push( "Home", event.buildLink( "" ) )`. `trail.parent()` and aliases are not affected.
    * Your own template, if it prints `<a href="#item.link#">` for every crumb, now prints `href=""` for a crumb with no link. Print that crumb as text.
    * A template that compares a link with the app root must test for an empty link. `len( item.link ) && item.link != event.buildLink( "" )` works on 2.x and 3.x.
* **The stock template encodes names and links.** `views/breadcrumbs/index.cfm` printed both as they were, so a name such as `R&D <Team>` lost `<Team>`, and a name holding markup ran as markup in every visitor's browser. Both now go through `encodeForHtml()`. A site that pushed markup in a name on purpose, such as an icon, will see it printed as text; use your own template, named with the `view` setting, for that. A plain name and link render exactly as before.

### Added

* **`breadcrumbs().renderSchema()`** returns the trail as a schema.org `BreadcrumbList` in a `<script type="application/ld+json">` tag, ready to print. **`breadcrumbs().schema()`** returns the same data as a struct with no `@context`, for a site that builds its own JSON-LD graph. Both take `eventName`, `breadcrumbs`, `baseUrl` and `pageUrl`. A crumb with no link has no `item`, a crumb with no name is skipped, every `item` is a full address, and a trail with no named crumbs gives an empty string or an empty struct. See "Structured Data" in the readme.
* **`schemaBaseUrl`** setting, default `""`. Your site's public origin, used by `schema()` and `renderSchema()` when no `baseUrl` is passed. It is app-scoped: a module contribution that declares it gets the "this is app-scoped" warning.
* The stock template prints a crumb with an empty or missing link as text, with no `<a>`, wherever it sits in the trail. It used to link every crumb but the last.

* **`breadcrumbs().isSafeLink( link )`** tells whether a link is safe to print as a link: it is not empty, and it has no scheme other than `http` or `https`. The stock template now uses it, so a crumb whose link is `javascript:alert(1)` is printed as text. Encoding alone did not stop that link from running on a click. A crumb with a `mailto:` or `tel:` link is printed as text too. A path, a `//host` address, a `#fragment` and a full `http(s)` address are linked as before. Your own template is not covered unless it calls `isSafeLink()` itself.

### Changed

* `BreadcrumbTrail` no longer injects `coldbox:RequestService`. It was only used to fill in the empty link.

### Changed

* The release process now uses the [commandbox-release](https://github.com/homestar9/commandbox-release) CommandBox module instead of the build kit in `build/`. See `RELEASE.md`.

## [2.3.0] - 2026-08-25

### Changed

* **A stopped parent chain no longer throws by default.** When `trail.parent()` reaches an event already in the chain, breadcrumb-buddy now logs a warning and returns nothing for that branch instead of throwing `BreadcrumbBuddy.CircularParentException`. Throwing lost every crumb the calling rule had already pushed, because `executeRule()` catches one level up — so a single bad chain emptied the whole trail and, on a site with event caching, that empty trail could be cached and served to real visitors. The recursion still stops, which was the guard's actual job. Set `throwOnError` to `true` to get the exception back; that path is unchanged and still tested.
* **Each step of a climb gets its own copy of the visited list.** One struct used to be passed by reference down the entire trail and stored on the trail object with `setVisited()`. Two consequences, both fixed: a *diamond* — two branches that legitimately meet at the same ancestor — was reported as a circular chain, and the list stayed alive on the trail after the climb finished instead of ending with the call. If you read `trail.getVisited()`, it now holds only that trail's own ancestors rather than everything the whole climb touched.
* `generate()`'s internal `visited` argument no longer defaults to `{}`. It is simply optional, so a caller that omits it always starts from an empty chain.
* The release and build process now runs from the build kit in `build/`. See `RELEASE.md`.
* Lucee 5 was dropped from the test matrix and Adobe 2025 was added. The engines now tested are Adobe 2023, Adobe 2025, Boxlang, and Lucee 6.

### Added

* **`cacheTrailsPerRequest`** setting, default `true`. Builds each event's trail once per request and reuses it. One page commonly asks for the same trail more than once — a visible bar plus a `BreadcrumbList` JSON-LD node — and a rule's inputs do not change between the handler finishing and the page rendering. The cache lives in the `request` scope, not the service's `variables` scope, because the service is a singleton shared by every thread. Callers get a copy, so editing a returned array cannot change what the next caller sees. Set it to `false` to build a fresh trail on every call.
* **`maxParentDepth`** setting, default `10`. A backstop that stops a runaway climb even when the visited list itself cannot be trusted. Hitting it behaves like a repeated event: a logged warning, or an exception when `throwOnError` is on.
* A module contribution that declares `maxParentDepth` or `cacheTrailsPerRequest` now gets the same "this is app-scoped" warning as `throwOnError` and `modules`, rather than the generic unknown-key message.

### Notes

* **Lucee 5 is no longer supported.** It was removed from the test matrix, so this release is only verified on Adobe 2023, Adobe 2025, Boxlang, and Lucee 6. That shrinking support list is why this is a minor release rather than a patch. The module code was not changed to require Lucee 6, so it may still run on Lucee 5, but that is no longer tested or supported.
* Nothing else here is breaking. The only behaviour that changed is what happens when a parent chain is already broken, and `throwOnError` restores the old outcome.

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


