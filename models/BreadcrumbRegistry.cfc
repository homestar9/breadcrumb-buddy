component
    singleton
    hint="I aggregate breadcrumb rules and aliases from the app config, contributing modules, and runtime registrations"
{
    // DI
    property name="settings" inject="coldbox:moduleSettings:breadcrumb-buddy";
    property name="controller" inject="coldbox";
    property name="logger" inject="logbox:logger:{this}";

    // The conventional settings key contributing modules declare in their ModuleConfig
    variables.CONTRIBUTION_KEY = "breadcrumb-buddy";

    // The settings a module may scope to itself. Everything else in a contribution is app-scoped
    // and gets warned about (see validateContribution).
    variables.SCOPED_SETTINGS = [ "view", "viewModule", "defaultEvent" ];

    // Everything a module contribution is allowed to declare
    variables.CONTRIBUTION_KEYS = [ "events", "aliases", "view", "viewModule", "defaultEvent" ];

    // Settings only the host app may set. A module that declares one of these gets a
    // message saying so, rather than the generic "unknown key" warning.
    variables.APP_SCOPED_SETTINGS = [ "throwOnError", "modules", "maxParentDepth", "cacheTrailsPerRequest", "schemaBaseUrl" ];

    /**
     * init
     * Sets up empty registry state. The snapshot is built lazily on first lookup
     * because injected dependencies are not available here.
     */
    function init() {
        // rules/aliases registered programmatically at runtime; survive rebuilds
        variables.runtimeEvents = {};
        variables.runtimeAliases = {};
        // aggregated lookup snapshot; rebuilt whenever dirty
        variables.snapshot = {
            "exactRules": {},
            "regexRules": [],
            "aliases": {},
            // per-module scoped settings, keyed by module name (see getModuleSettings)
            "moduleSettings": {}
        };
        variables.dirty = true;
        return this;
    }

    /**
     * findRule
     * Finds the rule for an event name. Exact key matches always win; if none is
     * found, anchored regex patterns are tried in deterministic order.
     * Returns { rule, pattern, source } or an empty struct when nothing matches.
     *
     * @eventName (string) The resolved event name to find a rule for
     */
    function findRule( required string eventName ) {
        ensureBuilt();

        if ( variables.snapshot.exactRules.keyExists( arguments.eventName ) ) {
            return variables.snapshot.exactRules[ arguments.eventName ];
        }

        for ( var entry in variables.snapshot.regexRules ) {
            if ( reFindNoCase( "^(?:" & entry.pattern & ")$", arguments.eventName ) ) {
                return entry;
            }
        }

        return {};
    }

    /**
     * resolveAlias
     * Resolves an alias to its target event name. Returns the input unchanged
     * when no alias is registered under that name.
     *
     * @name (string) The alias (or event name) to resolve
     */
    function resolveAlias( required string name ) {
        ensureBuilt();

        if ( variables.snapshot.aliases.keyExists( arguments.name ) ) {
            return variables.snapshot.aliases[ arguments.name ].target;
        }

        return arguments.name;
    }

    /**
     * getModuleSettings
     * Resolves the settings that apply to ONE event: `view`, `viewModule` and
     * `defaultEvent`.
     *
     * The owning module is the `module:` prefix of the event name (`caffeinecms:pages.index`
     * belongs to `caffeinecms`; `main.index` belongs to the app). Resolution runs
     * lowest to highest:
     *
     *   1. the app's global settings
     *   2. what that module contributed for itself
     *   3. the app's per-module override, `settings.modules[ moduleName ]`
     *
     * So a module only ever changes things for its OWN events, and the app always
     * gets the last word. An event with no module prefix, or one whose module
     * contributed nothing, simply gets the app's global settings.
     *
     * @eventName (string) The resolved event name whose settings we want
     */
    struct function getModuleSettings( required string eventName ) {
        ensureBuilt();

        // Tier 1: the app's globals are always the starting point
        var resolved = {
            "view": variables.settings.view,
            "viewModule": variables.settings.viewModule,
            "defaultEvent": variables.settings.defaultEvent
        };

        var moduleName = moduleOf( arguments.eventName );

        // Tiers 2 + 3 were already merged into the snapshot at build time
        if ( len( moduleName ) && variables.snapshot.moduleSettings.keyExists( moduleName ) ) {
            resolved.append( variables.snapshot.moduleSettings[ moduleName ], true );
        }

        return resolved;
    }

    /**
     * getDefaultRule
     * Returns the rule entry for the `defaultEvent` that applies to this event, or
     * an empty struct when no default is configured or no rule matches it.
     *
     * Passing the event name lets a module supply its own fallback for its own
     * screens (an unmapped `caffeinecms:*` event can land on the CMS dashboard
     * crumb) without changing what an unmapped APP event falls back to. Called with
     * no argument it uses the app's global `defaultEvent`, exactly as before.
     *
     * @eventName (string) The resolved event name we failed to find a rule for
     */
    function getDefaultRule( string eventName = "" ) {
        var defaultEvent = getModuleSettings( arguments.eventName ).defaultEvent;

        if ( !len( defaultEvent ) ) {
            return {};
        }
        return findRule( defaultEvent );
    }

    /**
     * register
     * Programmatically registers a breadcrumb rule at runtime. Runtime rules take
     * precedence over all configured rules; registering the same event twice
     * overwrites the previous rule (last registration wins).
     *
     * @event (string) The event name (or anchored regex pattern) the rule applies to
     * @rule (function) The rule closure: function( trail, event, rc, prc )
     */
    function register( required string event, required any rule ) {
        if ( variables.runtimeEvents.keyExists( arguments.event ) ) {
            variables.logger.info( "Breadcrumb rule [#arguments.event#] re-registered at runtime; previous rule replaced." );
        }
        variables.runtimeEvents[ arguments.event ] = arguments.rule;
        variables.dirty = true;
        return this;
    }

    /**
     * registerAlias
     * Programmatically registers an alias at runtime. Runtime aliases take
     * precedence over configured aliases; last registration wins.
     *
     * @alias (string) The alias name
     * @target (string) The event name the alias points to
     */
    function registerAlias( required string alias, required string target ) {
        if ( variables.runtimeAliases.keyExists( arguments.alias ) ) {
            variables.logger.info( "Breadcrumb alias [#arguments.alias#] re-registered at runtime; previous target replaced." );
        }
        variables.runtimeAliases[ arguments.alias ] = arguments.target;
        variables.dirty = true;
        return this;
    }

    /**
     * invalidate
     * Marks the snapshot as stale so it is rebuilt on the next lookup. Called by
     * the aggregator interceptor when modules load/unload after startup.
     */
    function invalidate() {
        variables.dirty = true;
        return this;
    }

    /**
     * clearRuntime
     * Removes ALL rules and aliases registered at runtime via register()/
     * registerAlias(). Configured rules are unaffected. Mainly useful for tests.
     */
    function clearRuntime() {
        variables.runtimeEvents = {};
        variables.runtimeAliases = {};
        variables.dirty = true;
        return this;
    }

    /**
     * isDirty
     * Returns true when the snapshot will be rebuilt on the next lookup.
     */
    boolean function isDirty() {
        return variables.dirty;
    }

    /**
     * getSnapshot
     * Returns the current aggregated snapshot (building it first if stale).
     * Mainly useful for debugging and tests.
     */
    function getSnapshot() {
        ensureBuilt();
        return variables.snapshot;
    }

    /**
     * ensureBuilt
     * Rebuilds the snapshot when stale. The build assembles a local struct and
     * swaps it in atomically, so a redundant concurrent rebuild is harmless.
     */
    private function ensureBuilt() {
        if ( variables.dirty ) {
            build();
        }
    }

    /**
     * build
     * Aggregates rules/aliases from all sources into a fresh snapshot.
     * Precedence (first wins): runtime registrations, then the global module
     * settings (app config merged over module defaults), then contributions from
     * other modules in alphabetical order. Conflicts are logged and skipped.
     *
     * A contributing module's own settings (view/viewModule/defaultEvent) are captured
     * here too, keyed by module name, with the app's `modules` overrides merged over the
     * top. Those are NOT rules -- they are read per-event by getModuleSettings().
     */
    private function build() {
        var snapshot = { "exactRules": {}, "regexRules": [], "aliases": {}, "moduleSettings": {} };
        // tracks regex patterns already claimed, for cross-tier conflict detection
        var seenPatterns = {};

        // Tier 1: runtime registrations (highest precedence)
        addTier( snapshot, seenPatterns, variables.runtimeEvents, variables.runtimeAliases, "runtime" );

        // Tier 2: global settings (module defaults merged with the app's config by ColdBox)
        addTier( snapshot, seenPatterns, variables.settings.events, variables.settings.aliases, "global" );

        // Tier 3: contributions from other modules, alphabetical for determinism
        var modules = variables.controller.getSetting( "modules" );
        var moduleNames = modules.keyArray();
        moduleNames.sort( "textnocase" );

        for ( var moduleName in moduleNames ) {
            if ( moduleName == variables.CONTRIBUTION_KEY ) {
                continue;
            }

            var moduleConfig = modules[ moduleName ];
            if ( moduleConfig.keyExists( "activated" ) && !moduleConfig.activated ) {
                continue;
            }
            if (
                !moduleConfig.keyExists( "settings" ) ||
                !moduleConfig.settings.keyExists( variables.CONTRIBUTION_KEY ) ||
                !isStruct( moduleConfig.settings[ variables.CONTRIBUTION_KEY ] )
            ) {
                continue;
            }

            var contribution = moduleConfig.settings[ variables.CONTRIBUTION_KEY ];

            validateContribution( moduleName, contribution );

            addTier(
                snapshot,
                seenPatterns,
                contribution.keyExists( "events" ) ? contribution.events : {},
                contribution.keyExists( "aliases" ) ? contribution.aliases : {},
                moduleName
            );

            // What this module asked for, for its own events only. A module that names a `view`
            // but no `viewModule` means a view inside ITSELF -- that is the only thing it could
            // sensibly mean -- so default it rather than making every module repeat its own name.
            var scoped = scopedSettings( contribution );
            if ( scoped.keyExists( "view" ) && !scoped.keyExists( "viewModule" ) ) {
                scoped[ "viewModule" ] = moduleName;
            }
            snapshot.moduleSettings[ moduleName ] = scoped;
        }

        // The app's per-module overrides beat what the module asked for, key by key. This runs
        // over its own key list, not the contributors', so the app can also configure a module
        // that contributed nothing at all.
        var hostOverrides = variables.settings.keyExists( "modules" ) && isStruct( variables.settings.modules )
            ? variables.settings.modules
            : {};

        for ( var moduleName in hostOverrides ) {
            if ( !isStruct( hostOverrides[ moduleName ] ) ) {
                continue;
            }
            if ( !snapshot.moduleSettings.keyExists( moduleName ) ) {
                snapshot.moduleSettings[ moduleName ] = {};
            }
            snapshot.moduleSettings[ moduleName ].append( scopedSettings( hostOverrides[ moduleName ] ), true );
        }

        // atomic swap
        variables.snapshot = snapshot;
        variables.dirty = false;
    }

    /**
     * scopedSettings
     * Picks the settings a module is allowed to scope to itself (`view`, `viewModule`,
     * `defaultEvent`) out of a contribution or an app override. Keys that are absent are
     * left absent rather than blanked, so "not set" stays distinguishable from "set to
     * empty" -- an empty `viewModule` legitimately means "a view in the app, not a module".
     *
     * @source (struct) A module contribution, or one entry of the app's `modules` override map
     */
    private struct function scopedSettings( required struct source ) {
        var scoped = {};

        for ( var key in variables.SCOPED_SETTINGS ) {
            if ( arguments.source.keyExists( key ) ) {
                scoped[ key ] = arguments.source[ key ];
            }
        }

        return scoped;
    }

    /**
     * validateContribution
     * Warns about keys a module contribution declares but breadcrumb-buddy will not act on.
     * Nothing is thrown and nothing is dropped: a bad key is simply ignored, exactly as
     * before, but now it says so instead of failing silently.
     *
     * The app-scoped keys get their own message because reaching for one is a signal that
     * the module wants something it should be asking the app for.
     *
     * @moduleName (string) The contributing module
     * @contribution (struct) Its `breadcrumb-buddy` settings struct
     */
    private function validateContribution( required string moduleName, required struct contribution ) {
        for ( var key in arguments.contribution ) {
            if ( variables.CONTRIBUTION_KEYS.findNoCase( key ) ) {
                continue;
            }

            if ( variables.APP_SCOPED_SETTINGS.findNoCase( key ) ) {
                variables.logger.warn(
                    "Breadcrumb setting [#key#] from module [#arguments.moduleName#] ignored: it is app-scoped. "
                    & "Set it in the app's moduleSettings for breadcrumb-buddy instead."
                );
                continue;
            }

            variables.logger.warn(
                "Unknown breadcrumb contribution key [#key#] from module [#arguments.moduleName#] ignored. "
                & "A module may declare: #variables.CONTRIBUTION_KEYS.toList( ', ' )#."
            );
        }
    }

    /**
     * moduleOf
     * Returns the module an event belongs to: the part before the colon in a module event
     * (`caffeinecms:pages.index` -> `caffeinecms`). An app event (`main.index`) has no
     * module, so this returns an empty string.
     *
     * @eventName (string) The resolved event name
     */
    private string function moduleOf( required string eventName ) {
        return arguments.eventName.find( ":" ) ? arguments.eventName.listFirst( ":" ) : "";
    }

    /**
     * addTier
     * Merges one source of events/aliases into the snapshot being built. Keys
     * already claimed by a higher-precedence tier are skipped with a warning.
     * Plain event-name keys become exact rules; anything containing regex
     * characters becomes an anchored regex rule. Keys within the tier are sorted
     * so regex ordering is deterministic.
     *
     * @snapshot (struct) The snapshot under construction
     * @seenPatterns (struct) Regex patterns already claimed by earlier tiers
     * @events (struct) Event key -> rule closure
     * @aliases (struct) Alias -> target event name
     * @source (string) Provenance label: "runtime", "global", or a module name
     */
    private function addTier(
        required struct snapshot,
        required struct seenPatterns,
        required struct events,
        required struct aliases,
        required string source
    ) {
        var eventKeys = arguments.events.keyArray();
        eventKeys.sort( "textnocase" );

        for ( var key in eventKeys ) {
            if ( isExactKey( key ) ) {
                if ( arguments.snapshot.exactRules.keyExists( key ) ) {
                    logConflict( "rule", key, arguments.snapshot.exactRules[ key ].source, arguments.source );
                    continue;
                }
                arguments.snapshot.exactRules[ key ] = {
                    "rule": arguments.events[ key ],
                    "pattern": key,
                    "source": arguments.source
                };
            } else {
                if ( arguments.seenPatterns.keyExists( key ) ) {
                    logConflict( "rule", key, arguments.seenPatterns[ key ], arguments.source );
                    continue;
                }
                arguments.seenPatterns[ key ] = arguments.source;
                arguments.snapshot.regexRules.append( {
                    "rule": arguments.events[ key ],
                    "pattern": key,
                    "source": arguments.source
                } );
            }
        }

        var aliasKeys = arguments.aliases.keyArray();
        aliasKeys.sort( "textnocase" );

        var isModuleTier = ( arguments.source != "runtime" && arguments.source != "global" );

        for ( var alias in aliasKeys ) {
            // Aliases are ONE global namespace shared by the app and every module, and the app
            // always wins a collision. A module that claims a bare name like "home" is really
            // claiming it app-wide, and will silently lose to the app -- or silently beat
            // another module. Prefixing keeps it yours.
            if ( isModuleTier && alias.left( len( arguments.source ) + 1 ) != ( arguments.source & ":" ) ) {
                variables.logger.warn(
                    "Breadcrumb alias [#alias#] from module [#arguments.source#] is not prefixed with its module name. "
                    & "Name it [#arguments.source#:#alias#] so it cannot collide with the app or another module."
                );
            }

            if ( arguments.snapshot.aliases.keyExists( alias ) ) {
                logConflict( "alias", alias, arguments.snapshot.aliases[ alias ].source, arguments.source );
                continue;
            }
            arguments.snapshot.aliases[ alias ] = {
                "target": arguments.aliases[ alias ],
                "source": arguments.source
            };
        }
    }

    /**
     * isExactKey
     * Returns true when a key is a plain event name (letters, numbers, dots,
     * colons, dashes, underscores) rather than a regex pattern.
     *
     * @key (string) The events struct key to classify
     */
    private boolean function isExactKey( required string key ) {
        return reFind( "^[a-zA-Z0-9_.:\-]+$", arguments.key ) > 0;
    }

    /**
     * logConflict
     * Warns that a lower-precedence source tried to claim a key already owned
     * by a higher-precedence source.
     *
     * @kind (string) "rule" or "alias"
     * @key (string) The conflicting key
     * @winner (string) The source that kept the key
     * @loser (string) The source whose entry was skipped
     */
    private function logConflict(
        required string kind,
        required string key,
        required string winner,
        required string loser
    ) {
        variables.logger.warn(
            "Breadcrumb #arguments.kind# [#arguments.key#] from [#arguments.loser#] ignored; already defined by [#arguments.winner#]."
        );
    }

}
