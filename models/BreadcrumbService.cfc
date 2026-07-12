component
    singleton
{
    property name="settings" inject="coldbox:moduleSettings:breadcrumb-buddy";
    property name="registry" inject="BreadcrumbRegistry@breadcrumb-buddy";
    property name="requestService" inject="coldbox:RequestService";
    property name="wirebox" inject="Wirebox";
    property name="renderer" inject="provider:coldbox:renderer";
    property name="logger" inject="logbox:logger:{this}";


    /**
     * init
     * Constructor
     */
    function init() {
        return this;
    }

    /**
     * generate
     * Builds the breadcrumb trail for an event and returns its crumbs.
     *
     * @eventName (string) The event name to generate breadcrumbs for. Can match an exact event key, a regex pattern in the events settings, or an alias.
     * @visited (struct) INTERNAL. Tracks events already visited in this trail chain to guard against circular parent() references.
     */
    function generate(
        string eventName = requestService.getContext().getCurrentEvent(),
        struct visited = {}
    ) {

        // Get the current request context
        var context = variables.requestService.getContext();
        var rc = context.getCollection();
        var prc = context.getPrivateCollection();

        // instantiate a new trail
        var trail = variables.wirebox.getInstance( "BreadcrumbTrail@breadcrumb-buddy" );

        // check for aliases
        var resolvedEventName = variables.registry.resolveAlias( arguments.eventName );

        // Circular parent chains (A -> B -> A) would recurse forever; fail loudly instead
        if ( arguments.visited.keyExists( resolvedEventName ) ) {
            throw(
                type = "BreadcrumbBuddy.CircularParentException",
                message = "Circular breadcrumb parent chain detected for event [#resolvedEventName#]. Events in chain: [#arguments.visited.keyList()#]"
            );
        }
        arguments.visited[ resolvedEventName ] = true;
        trail.setVisited( arguments.visited );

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

        return trail.getCrumbs();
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
     * Executes a matched rule closure. Errors are logged (never dumped to the
     * page); when the `throwOnError` setting is true they are rethrown so the
     * app's exception handling can surface them.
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
            rule( arguments.trail, arguments.context, arguments.rc, arguments.prc );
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
