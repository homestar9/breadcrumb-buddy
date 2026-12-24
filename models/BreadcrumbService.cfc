component
    singleton
{
    property name="settings" inject="coldbox:moduleSettings:breadcrumb-buddy";
    property name="registry" inject="BreadcrumbRegistry@breadcrumb-buddy";
    property name="schemaBuilder" inject="BreadcrumbSchema@breadcrumb-buddy";
    property name="requestService" inject="coldbox:RequestService";
    property name="wirebox" inject="Wirebox";
    property name="renderer" inject="provider:coldbox:renderer";
    property name="logger" inject="logbox:logger:{this}";

    // How long a request waits for another request to leave a closure rule (Adobe ColdFusion only)
    variables.RULE_LOCK_SECONDS = 5;

    /**
     * init
     * Constructor
     */
    function init() {
        // Adobe ColdFusion gives one call of a closure another call's arguments when two
        // threads run the same closure object at the same moment (BCRUMB-5). A rule is one
        // closure shared by every request, so executeRule() runs it one caller at a time
        // there. Lucee and BoxLang keep each call's arguments apart and need no lock.
        variables.lockClosureRules = server.keyExists( "coldfusion" )
            && findNoCase( "ColdFusion", server.coldfusion.productName ) > 0;
        variables.javaSystem = createObject( "java", "java.lang.System" );
        return this;
    }

    /**
     * generate
     * Builds the breadcrumb trail for an event and returns its crumbs.
     *
     * @eventName (string) The event name to generate breadcrumbs for. Can match an exact event key, a regex pattern in the events settings, or an alias.
     * @visited (struct) INTERNAL. The ancestors already climbed through on this branch. Callers omit it; only BreadcrumbTrail.parent() passes it.
     */
    function generate(
        string eventName = requestService.getContext().getCurrentEvent(),
        struct visited
    ) {

        // Get the current request context
        var context = variables.requestService.getContext();
        var rc = context.getCollection();
        var prc = context.getPrivateCollection();

        // check for aliases
        var resolvedEventName = variables.registry.resolveAlias( arguments.eventName );

        // A call that passes no chain is starting a fresh trail rather than climbing an
        // existing one. Those are the only ones worth caching: one page often asks for
        // the same trail more than once (a visible bar plus a JSON-LD node).
        var isNewTrail = !arguments.keyExists( "visited" );

        if ( isNewTrail && variables.settings.cacheTrailsPerRequest ) {
            var cache = requestTrailCache();
            if ( cache.keyExists( resolvedEventName ) ) {
                return duplicate( cache[ resolvedEventName ] );
            }
        }

        // Every step gets its own copy of the chain. One shared struct used to travel the
        // whole climb, which made two branches that meet at the same ancestor look like a
        // loop, and left the struct alive on the trail after the climb had finished.
        var chain = isNewTrail ? {} : arguments.visited.copy();

        // Seeing an event twice means the parent rules point in a loop (A -> B -> A).
        // Climbing further would never end, so stop this branch here.
        if ( chain.keyExists( resolvedEventName ) ) {
            return haltChain(
                "BreadcrumbBuddy.CircularParentException",
                "Breadcrumb parent chain repeated event [#resolvedEventName#] and was stopped. Events in chain: [#chain.keyList()#]"
            );
        }

        // Second guard, in case the chain itself cannot be trusted. A depth limit stops a
        // runaway climb even when the visited list is wrong.
        if ( chain.count() >= variables.settings.maxParentDepth ) {
            return haltChain(
                "BreadcrumbBuddy.MaxParentDepthException",
                "Breadcrumb parent chain reached the maxParentDepth limit of [#variables.settings.maxParentDepth#] at event [#resolvedEventName#]. Events in chain: [#chain.keyList()#]"
            );
        }

        chain[ resolvedEventName ] = true;

        // instantiate a new trail
        var trail = variables.wirebox.getInstance( "BreadcrumbTrail@breadcrumb-buddy" );
        trail.setVisited( chain );

        // Find and execute the matching rule, or fall back to the default rule. The event name
        // goes into getDefaultRule() so an unmapped MODULE event can fall back to that module's
        // own default without changing what an unmapped APP event falls back to.
        var match = variables.registry.findRule( resolvedEventName );
        if ( match.isEmpty() ) {
            match = variables.registry.getDefaultRule( resolvedEventName );
        }

        if ( !match.isEmpty() ) {
            executeRule( match, trail, context, rc, prc, resolvedEventName );
        }

        var crumbs = trail.getCrumbs();

        if ( isNewTrail && variables.settings.cacheTrailsPerRequest ) {
            // store a copy, so a caller that edits the array it received cannot change
            // what the next caller gets
            requestTrailCache()[ resolvedEventName ] = duplicate( crumbs );
        }

        return crumbs;
    }

    /**
     * haltChain
     * Stops a parent chain that cannot safely continue, and hands back nothing for that
     * branch so the rest of the trail still renders. A stopped chain is a warning, not a
     * failure: throwing here would lose every crumb the calling rule had already pushed,
     * because executeRule() catches one level up. Apps that want it to fail can turn on
     * the throwOnError debugging switch.
     *
     * @type (string) The exception type to throw when throwOnError is on
     * @message (string) What went wrong, used for both the log line and the exception
     */
    private array function haltChain( required string type, required string message ) {
        variables.logger.warn( arguments.message );

        if ( variables.settings.throwOnError ) {
            throw( type = arguments.type, message = arguments.message );
        }

        return [];
    }

    /**
     * requestTrailCache
     * The store of finished trails for the current request, created on first use.
     *
     * This lives in the request scope on purpose. The service is a singleton shared by
     * every thread, so keeping per-request data in its variables scope would let one
     * request read another request's trails.
     */
    private struct function requestTrailCache() {
        if ( !request.keyExists( "$breadcrumbBuddyTrails" ) ) {
            request[ "$breadcrumbBuddyTrails" ] = {};
        }
        return request[ "$breadcrumbBuddyTrails" ];
    }

    /**
     * render
     * Renders the breadcrumb trail
     *
     * The template comes from whichever module the event belongs to, so a module's own
     * screens can render in its own template while the rest of the app keeps yours. Pass
     * `view`/`viewModule` to override that for a single call.
     *
     * @eventName (string) The event name to generate breadcrumbs for. Defaults to the current event
     * @breadcrumbs (array) overrides any breadcrumbs that might have been generated [ { name: "", link: "" } ]
     * @view (string) Overrides the view this trail renders with
     * @viewModule (string) The module that `view` lives in. Empty means the app's own views
     */
    function render(
        string eventName = requestService.getContext().getCurrentEvent(),
        array breadcrumbs,
        string view,
        string viewModule
    ) {

        // if we don't have a breadcrumbs override, generate one
        if ( !arguments.keyExists( "breadcrumbs" ) ) {
            arguments.breadcrumbs = generate( eventName );
        }

        // app globals, then whatever this event's module scoped to itself
        var resolved = variables.registry.getModuleSettings(
            variables.registry.resolveAlias( arguments.eventName )
        );

        return renderer.view(
            view = arguments.keyExists( "view" ) ? arguments.view : resolved.view,
            module = arguments.keyExists( "viewModule" ) ? arguments.viewModule : resolved.viewModule,
            args = {
                "breadcrumbs": arguments.breadcrumbs
            }
        )
    }

    /**
     * schema
     * Returns the trail as a schema.org BreadcrumbList struct, for a site that builds its
     * own JSON-LD graph. The struct has no `@context`, and it is EMPTY when the trail has
     * no named crumbs. The rules live in BreadcrumbSchema.build().
     *
     * @eventName (string) The event name to generate breadcrumbs for. Defaults to the current event
     * @breadcrumbs (array) Used in place of the generated trail [ { name: "", link: "" } ]
     * @baseUrl (string) The site's public origin, e.g. "https://example.com". Defaults to the `schemaBaseUrl` setting
     * @pageUrl (string) The page's own address, used for `@id`. Left out of the data when empty
     */
    struct function schema(
        string eventName = requestService.getContext().getCurrentEvent(),
        array breadcrumbs,
        string baseUrl = settings.schemaBaseUrl,
        string pageUrl = ""
    ) {
        return variables.schemaBuilder.build(
            crumbs = isNull( arguments.breadcrumbs ) ? generate( arguments.eventName ) : arguments.breadcrumbs,
            baseUrl = arguments.baseUrl,
            pageUrl = arguments.pageUrl,
            requestRoot = variables.requestService.getContext().buildLink( "" )
        );
    }

    /**
     * renderSchema
     * Returns the trail as a `<script type="application/ld+json">` tag, ready to print, or
     * an empty string when the trail has no named crumbs. Takes the same arguments as schema().
     *
     * @eventName (string) The event name to generate breadcrumbs for. Defaults to the current event
     * @breadcrumbs (array) Used in place of the generated trail [ { name: "", link: "" } ]
     * @baseUrl (string) The site's public origin, e.g. "https://example.com". Defaults to the `schemaBaseUrl` setting
     * @pageUrl (string) The page's own address, used for `@id`. Left out of the data when empty
     */
    string function renderSchema(
        string eventName = requestService.getContext().getCurrentEvent(),
        array breadcrumbs,
        string baseUrl = settings.schemaBaseUrl,
        string pageUrl = ""
    ) {
        return variables.schemaBuilder.toScriptTag( schema( argumentCollection = arguments ) );
    }

    /**
     * isSafeLink
     * Whether a crumb's link is safe to print as a link: not empty, and with no scheme
     * other than http or https. The stock template uses it, and your own template can too:
     * `breadcrumbs().isSafeLink( item.link )`. The rule lives in BreadcrumbSchema.isSafeLink(),
     * so the visible trail and the structured data cannot disagree.
     *
     * @link (string) The link to test
     */
    boolean function isSafeLink( required string link ) {
        return variables.schemaBuilder.isSafeLink( arguments.link );
    }

    /**
     * register
     * Registers a breadcrumb rule at runtime (e.g. from a module's onLoad or a
     * handler). Runtime rules win over all configured rules; last registration wins.
     *
     * @event (string) The event name (or regex pattern) the rule applies to
     * @rule (function) The rule closure: function( trail, event, rc, prc )
     */
    function register( required string event, required any rule ) {
        variables.registry.register( arguments.event, arguments.rule );
        return this;
    }

    /**
     * registerAlias
     * Registers an alias at runtime. Runtime aliases win over configured aliases.
     *
     * @alias (string) The alias name
     * @target (string) The event name the alias points to
     */
    function registerAlias( required string alias, required string target ) {
        variables.registry.registerAlias( arguments.alias, arguments.target );
        return this;
    }

    /**
     * executeRule
     * Executes a matched rule. Errors are logged (never dumped to the
     * page); when the `throwOnError` setting is true they are rethrown so the
     * app's exception handling can surface them.
     *
     * On Adobe ColdFusion a closure rule runs inside a lock of its own, so two requests
     * are never inside the same closure together (see init()). A rule that is a named
     * function is called directly. Waiting longer than RULE_LOCK_SECONDS for the lock is
     * an error like any other the rule throws. Locks are taken from child to parent, and
     * a circular parent chain is stopped before its rule runs, so two requests cannot
     * hold each other's locks.
     *
     * @match (struct) The matched rule entry: { rule, pattern, source }
     * @trail (BreadcrumbTrail) The trail being built
     * @context (any) The current request context
     * @rc (struct) The request collection
     * @prc (struct) The private request collection
     * @eventName (string) The resolved event name, for error messages
     */
    private function executeRule(
        required struct match,
        required any trail,
        required any context,
        required struct rc,
        required struct prc,
        required string eventName
    ) {
        var rule = arguments.match.rule;

        if ( !isClosure( rule ) && !isCustomFunction( rule ) ) {
            return;
        }

        try {
            if ( variables.lockClosureRules && isClosure( rule ) ) {
                // one lock per closure object: the same closure can sit under two event keys
                lock
                    name="breadcrumb-buddy.rule.#variables.javaSystem.identityHashCode( rule )#"
                    type="exclusive"
                    timeout=variables.RULE_LOCK_SECONDS
                    throwOnTimeout=true {
                    rule( arguments.trail, arguments.context, arguments.rc, arguments.prc );
                }
            } else {
                rule( arguments.trail, arguments.context, arguments.rc, arguments.prc );
            }
        } catch ( any e ) {
            variables.logger.error(
                "Error in breadcrumb rule [#arguments.match.pattern#] (source: #arguments.match.source#) for event [#arguments.eventName#]: #e.message#",
                e
            );
            if ( variables.settings.throwOnError ) {
                rethrow;
            }
        }
    }

}
