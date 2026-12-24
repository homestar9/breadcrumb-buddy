# AGENTS.md

**Breadrcumb Buddy** is a ColdBox module that simplifies breadcrumb navigation for your web applications. It generates dynamic breadcrumbs based on ColdBox events, supports aliases for intuitive usage, and allows recursive entity hierarchies (e.g., nested pages). It is designed to be as plug-and-play as possible, with minimal configuration required. Breadcrumb Buddy is compatible with ColdBox 8.x and above.

This document provides an overview of the project structure, conventions, dependencies, and AI integration guidelines for agents working on this codebase. It is designed to be a **living document that evolves** with the project, so please update it if you make changes that affect the information contained herein or if you discover new incofmration that should be shared with future LLM sessions to improve efficienty, productivity, and code quality.

## Stack

- **Language:** CFML (ColdFusion Markup Language)
- **Framework:** ColdBox 8.x+ (MVC, Dependency Injection via WireBox). The vendored framework in `test-harness/coldbox/` is ColdBox 8.x.
- **Engines:** Lucee 6, Adobe ColdFusion 2023, Adobe ColdFusion 2025, and Boxlang (`server-lucee@6.json`, `server-adobe@2023.json`, `server-adobe@2025.json`, `server-boxlang-cfml@1.json`)
- **Test Framework:** TestBox 7.x (BDD-style specs. Unit and integration tests)
- **Package Manager:** CommandBox (ForgeBox dependencies in `box.json`)

## Issue Tracking

Jira: https://angrysam.atlassian.net | Project: BCRUMB | Use Atlassian MCP.

For ticket-related work:

- Read the description, acceptance criteria, and relevant comments before acting.
- Move to "In Progress" when implementation starts.
- Prefix related commits with the issue key. (e.g., `ISSUE-XX: Summary`).
- When implementation and validation are complete, add one review comment briefly summarizing changes, results, remaining issues, and commit hashes; move to "Waiting" status.
- Move to "Done" only after explicit user acceptance.
- It is okay to work on on related tickets on a single branch.

## Common commands

All commands are run via [CommandBox](https://commandbox.ortusbooks.com/) (`box`). There is no Node/npm tooling in this repo.

```bash
# install dev deps (TestBox, cfformat, etc.) for the package and the test harness
box run-script install:dependencies

# start an engine — port 60320, webroot is test-harness/
box run-script start:lucee6      # also: start:2023, start:2025, start:boxlang
box server open                  # open the running server in a browser

# stop / forget / logs follow the same pattern
box run-script stop:lucee6
box run-script logs:lucee6
box run-script forget:lucee6

# run the full TestBox suite from the CLI (after the server is running)
box testbox run

# or in the browser:
# http://localhost:60320/tests/runner.cfm
# Plain-text output:
# http://localhost:60320/tests/runner.cfm?reporter=text

# run a single bundle/spec via URL params
# http://localhost:60320/tests/runner.cfm?bundles=tests.specs.unit.BreadcrumbRegistry
# http://localhost:60320/tests/runner.cfm?directory=tests.specs.unit

# test every engine in turn (Adobe 2023, Adobe 2025, Boxlang, Lucee 6)
box release test

# release / build (commandbox-release: box install commandbox-release)
box release package            # builds and checks the zip only
box release check              # reports whether the project is ready to release
box release publish --dryRun   # full rehearsal, publishes nothing
box release publish            # publishes to ForgeBox, tags, creates the GitHub Release
box release gitflow minor      # Gitflow: branch, bump, merge and publish in one command
```

The release steps live in [RELEASE.md](RELEASE.md). The commands come from the
[commandbox-release](https://github.com/homestar9/commandbox-release) CommandBox module, which
is installed once per machine, not copied into the repo. Settings are in `release.json`, and
the `box.json` `ignore` list decides what goes in the package. Release tags use a `v` prefix, so 2.3.0 is
tagged `v2.3.0`.

## Architecture (as of v3.0.0)

Breadcrumb-Buddy is a small module with five moving parts:

```
breadcrumbs() mixin (helpers/Mixins.cfm, injected app-wide via this.applicationHelper)
    └─> BreadcrumbService (models/BreadcrumbService.cfc, singleton)
            ├─ generate( eventName, visited )  — builds a trail for an event
            ├─ render( eventName, breadcrumbs, view, viewModule )
            │                                  — renders the trail; the template comes from
            │                                    the EVENT's module unless overridden here
            ├─ schema( eventName, breadcrumbs, baseUrl, pageUrl ) / renderSchema( same )
            │                                  — the trail as schema.org BreadcrumbList data:
            │                                    a struct, or a ready-to-print JSON-LD tag
            ├─ register()/registerAlias()       — runtime rule registration passthroughs
            └─> BreadcrumbRegistry (models/BreadcrumbRegistry.cfc, singleton)
                    — aggregates rules/aliases from THREE tiers (precedence order):
                      1. runtime registrations (register()/registerAlias(); survive rebuilds)
                      2. global settings (module defaults merged with the app's
                         moduleSettings["breadcrumb-buddy"] by ColdBox)
                      3. contributions from other modules: any module declaring a
                         "breadcrumb-buddy" key in its OWN ModuleConfig settings,
                         alphabetical order
                    — ALSO captures per-module settings (see below)
                    — snapshot is built LAZILY on first lookup (load-order independent)
                      and invalidated by interceptors/BreadcrumbAggregator.cfc on
                      postModuleLoad/postModuleUnload
            └─> BreadcrumbTrail (models/BreadcrumbTrail.cfc, TRANSIENT — one per generate())
                    ├─ push( name, link )   — append ONE literal crumb (never resolves
                    │                         aliases/events — deliberate design decision).
                    │                         The link is stored AS GIVEN; "" = no link
                    └─ parent( eventName )  — prepend another event's trail (re-enters
                                              generate(); a shared `visited` struct guards
                                              against cycles → BreadcrumbBuddy.CircularParentException)
            └─> BreadcrumbSchema (models/BreadcrumbSchema.cfc, singleton)
                    ├─ build( crumbs, baseUrl, pageUrl, requestRoot ) — crumbs → BreadcrumbList struct
                    └─ toScriptTag( node )  — struct → <script type="application/ld+json">
                    — never touches the request: the service passes in event.buildLink( "" )
                      as requestRoot, so every URL rule can be tested with plain arguments
```

**A crumb is `{ name, link }` and nothing else (v3.0.0, deliberate — do NOT "fix" back).**

- An empty `link` means the crumb has no link, and `len( crumb.link )` is the ONLY test for it. Before 3.0
  `push()` replaced an empty link with the app's root address, so "no link" and "links home" looked the
  same and consumers (caffeineCMS) guessed by comparing links with the app root. Do not bring that default
  back, and do not add a second key such as `hasLink`: two fields can disagree, and crumbs passed straight
  to `render( breadcrumbs = [...] )` or `schema( breadcrumbs = [...] )` would not have it.
- Names are PLAIN TEXT in the trail. Each output encodes for itself: the stock template with
  `encodeForHtml()` (links too: BoxLang has no `encodeForHtmlAttribute()` without bx-esapi), the JSON-LD with `serializeJSON()` plus `<` written as
  its `\u003c` escape (so a name holding `</script>` cannot close the tag). Never encode inside a rule or in `push()`.
- `schemaBaseUrl` is app-scoped, like `throwOnError`.
- **One rule decides whether a link may be printed as a link:** `BreadcrumbSchema.isSafeLink()`, exposed to
  templates as `breadcrumbs().isSafeLink()`. It is an ALLOW-list (no scheme, or http/https), because
  encoding does not stop `javascript:`. The stock template and the JSON-LD both call it; do not add a
  second copy of the test anywhere.

**Per-module settings (v2.1.0) — the invariant is: a module can never change what the APP does.**

A contribution may carry `view`, `viewModule` and `defaultEvent` alongside its `events`/`aliases`. Those
are NOT rules — `build()` captures them into `snapshot.moduleSettings[ moduleName ]`, and
`getModuleSettings( eventName )` reads them back per event. The owning module is the `module:` prefix of
the **event being resolved**, not `event.getCurrentModule()`: `trail.parent()` re-enters `generate()` for
events belonging to other modules all the time, so the request's module is the wrong question.

Resolution, lowest to highest: system defaults → app's global settings → the module's own contribution →
the app's `settings.modules[ name ]` override → an explicit `render( view=, viewModule= )` argument.

Three things are deliberate:

- **`throwOnError` is app-scoped.** A module must never be able to turn the host's exception behavior on.
- **Aliases are ONE global namespace.** They are not module-scoped, because a trail crosses module
  boundaries constantly and `parent( "home" )` must mean one thing. Modules are told to prefix
  (`mymodule:dashboard`) and get a `logger.warn()` when they don't.
- **Illegal/unknown contribution keys warn.** They used to be discarded in silence, which is exactly how a
  consuming module (caffeineCMS) ended up reaching around the API and overwriting the app's global
  settings instead. If breadcrumb-buddy won't act on a key, it says so.

**Matching semantics (v2.0.0, deliberate — do NOT "fix" back):**

1. Exact event-name keys are matched first (case-insensitive O(1) struct lookup).
2. If no exact key matches, regex pattern keys are tried, ANCHORED (`^(?:pattern)$`), in deterministic (tier, then sorted-key) order. `posts` does NOT match `posts.index`; `posts\..*` does.
3. No match → the `defaultEvent` rule runs.
4. Conflicts across tiers: higher tier wins, `logger.warn()` fired. This was a breaking change in 2.0.0 (pre-2.0 used unordered struct iteration + unanchored reFindNoCase).

**Error handling:** rule closures are executed in a try/catch; errors are logged via LogBox and swallowed unless the `throwOnError` setting is true (then rethrown). Never `writeDump()`.

**Tests:** `test-harness/` is a full ColdBox app (webroot). The module is loaded LATE via `registerAndActivateModule` in `config/Coldbox.cfc` `afterAspectsLoad`, so the sample modules in `test-harness/modules_app/` load BEFORE breadcrumb-buddy on purpose — it proves discovery is load-order independent. Three fixtures, each covering one contribution shape: `testmodule` (rules + its own view and defaultEvent), `plainmodule` (rules only, so it inherits the app's settings — and the app overrides its view from the outside via `modules.plainmodule`), and `badmodule` (illegal and unknown keys, which must be ignored and warned). Specs live in `test-harness/tests/specs/{unit,integration}/`; integration specs use jSoup (loaded via cbjavaloader) for HTML assertions. The registry is a singleton: specs that call `register()` must clean up with `clearRuntime()`.

### Code Style

- **Handler naming:** Plural nouns (Users.cfc, Orders.cfc)
- **Dependency injection:** Use `property name="service" inject` over manual getInstance()
- **Singletons:** Gateways, clients, services are `singleton` scope (one instance per app lifecycle)
- **DI:** Use `property inject="..."` for WireBox injection. Use `provider:` prefix for lazy/virtual injection. When injecting Qb's `queryBuilder` always use `provider:QueryBuilder@qb` to avoid shared state issues and always return a fresh instance. Place injected properties below the regular, persisted, properties.
- **Naming:** PascalCase for components, camelCase for methods/variables. Gateway methods match API actions (e.g., `addQuote`).
- **Logging:** LogBox logger injected via `property name="logger" inject="logbox:logger:{this}"`. Use `logger.error()` for failures.
- **Member Functions** Use CFML member functions, when available over passing variables into the function. Example: prefer `myArray.append(value)` over `arrayAppend(myArray, value)`. The only exception is when writing tests and using loops/each. In those cases, prefer `for` loops for better stack traces. Example: prefer `for ( ar item in myArray ) { ... }` over `myArray.each( function( item ) { ... } )` or prefer `for ( var key in myStruct ) { ... }` over `myStruct.each( function( key, value ) { ... }`.
- **CFML Structs** When checking for key existence, use the member function `keyExists()` instead of `structKeyExists()` always. Example: prefer `myStruct.keyExists( "key" )` over `structKeyExists( myStruct, "key" )`.
- **Method Comments:** Every method in a component (public and private) should have a docblock comment above it describing its purpose and any non-obvious behavior. Keep them concise — one short paragraph or a few bullet points is sufficient.
- **Handler Scopes:** `rc` = raw request input only (use `param` for defaults, never mutate). `prc` = all normalized/validated/derived values. `var`/`local` = throwaway intermediates only.
- **Avoid Value Pairs Routing**: Set `valuePairTranslation( false )` and avoid extra name-value pairs in the URL. Example: prefer `/users/123` over `/users/id/123`. 
- Do not run `run-script format` or `cfformat` on the codebase. I will run manually.

### Gotchas to watch out for

- **DI Availability:** When injecting a property with `inject="..."`, the property is not available in the `init()` method. If you need to perform setup that requires injected dependencies, use the `onDiComplete()` method instead, which is called by WireBox after injection is complete.
- **A stored closure is not thread-safe on Adobe ColdFusion (BCRUMB-5).** Adobe keeps one page context per closure object, so when two requests are inside the same closure, an unscoped read (`prc.name`, `trail`) can return the other call's value. Reproduced with web requests on 2023 update 21 and 2025 update 12.
  - `BreadcrumbService.executeRule()` runs every rule inside ONE lock per service instance, on Adobe only. Do not split it into a lock per rule: rules share helper closures, and a rule holds its lock while `parent()` runs the next one, so two requests climbing in opposite directions would block each other.
  - Never call a rule from anywhere else, and never store another closure that requests call without the same care.
  - Test it with simultaneous web requests (`specs/integration/ConcurrentRequests.cfc`). Adobe 2025 fixed the case where a `cfthread` calls the closure, so a spec that calls a rule from a thread passes there with the bug present. The fixture must read its arguments unscoped after a pause: `arguments.x` reads came back right even without a lock.
- **`this.version` in `ModuleConfig.cfc` is not stamped by the release command.** `box release` only
  changes `box.json`; 2.3.0 shipped with `this.version = "2.2.0"`. Update it by hand when the version changes.
- **Adobe 2025 needs Java 17.** CommandBox ships with Java 11, and ColdFusion 2025 is compiled
  for Java 17. Without a matching JRE the server dies at startup with
  `UnsupportedClassVersionError ... class file version 61.0`, and the test runner just reports
  that the engine never answered. `server-adobe@2025.json` sets `jvm.javaVersion` to
  `openjdk17` to handle this. Adobe 2023 runs fine on Java 11, so only the 2025 config needs it.

## AI Integration

This project includes AI-powered development assistance with guidelines, skills, and MCP documentation servers.

### Directory Structure

```
/.agents/
  /manifest.json       - AI configuration (language, agents, guidelines, skills, MCP servers)
  /guidelines/         - Framework documentation and best practices
    /core/             - Core ColdBox/BoxLang guidelines
    /modules/          - Module-specific guidelines
    /custom/           - Your custom guidelines
    /overrides/        - Override core guidelines
  /skills/             - Implementation cookbooks (how-to guides)
    /{name}/           - One folder per skill (flat, no subdirectories)
      SKILL.md         - Skill content (fetched from registry or created locally)
  /skills-custom/      - Additional tracked skills (how-to guides)
    /{name}/           - One folder per skill (flat, no subdirectories)
      SKILL.md         - Skill content (fetched from registry or created locally)
/.mcp.json             - MCP server configurations (core, module, custom)
```

### Manifest

The `.agents/manifest.json` file contains the complete AI integration configuration:

**Reading the manifest** helps you understand available resources and project configuration.

### Using Guidelines & Skills

Guidelines and skills are stored locally in `.agents/`. Load them explicitly when you need framework fundamentals via `read_file`. 

**Core Guidelines** (`.agents/guidelines/core/`) — `read_file` on `.agents/guidelines/core/coldbox.md` — ColdBox frameworkconventions, handler/routing/DI reference
**Module Guidelines** — load by name on request from `.agents/guidelines/modules/`.
**Skills** (`.agents/skills/{name}/SKILL.md`) — step-by-step implementation patterns. See manifest for skill names and descriptions.
**Skills (Custom)** (`.agents/skills-custom/{name}/SKILL.md`) — more step-by-step implementation patterns. See manifest for skill names and descriptions.

## Communication Preferences

- Be direct. Skip preamble.
- Default responses to under 150 words. Match length to question complexity — a yes/no question gets a yes/no answer. No restating the question, no trailing summary of what you just did.
- When a response genuinely needs more than 150 words, prefer structure over prose. Use a table or numbered list of concerns, options, risks, or avenues so I can probe specific items in a follow-up rather than parsing a wall of text.
- For multi-step procedures with branching decisions, don't dump the full instructions at once. First show a numbered outline of the steps — one or two lines each — so I can see the whole path and the branch points. Then walk through them interactively: one step at a time, waiting for me to paste terminal output or ask about tradeoffs before you move on.
- When presenting options, state your recommendation and why.
- If something seems wrong or risky about what I'm asking, say so before proceeding.

<!-- COLDBOX-CLI:START -->
<!-- ⚡ This section is managed by ColdBox CLI and will be refreshed on `coldbox ai refresh`. -->
<!-- ⚠️  Do NOT edit content between COLDBOX-CLI:START and COLDBOX-CLI:END markers — changes will be overwritten. -->
<!-- COLDBOX-CLI:END -->