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
        variables.snapshot = { "exactRules": {}, "regexRules": [], "aliases": {} };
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
     * getDefaultRule
     * Returns the rule entry for the configured `defaultEvent`, or an empty
     * struct when no default is configured or no rule matches it.
     */
    function getDefaultRule() {
        if ( !len( variables.settings.defaultEvent ) ) {
            return {};
        }
        return findRule( variables.settings.defaultEvent );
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
     */
    private function build() {
        var snapshot = { "exactRules": {}, "regexRules": [], "aliases": {} };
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
            addTier(
                snapshot,
                seenPatterns,
                contribution.keyExists( "events" ) ? contribution.events : {},
                contribution.keyExists( "aliases" ) ? contribution.aliases : {},
                moduleName
            );
        }

        // atomic swap
        variables.snapshot = snapshot;
        variables.dirty = false;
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

        for ( var alias in aliasKeys ) {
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
