/**
 * Copyright Since 2005 ColdBox Framework by Luis Majano and Ortus Solutions, Corp
 * www.ortussolutions.com
 * ---
 */
component {

	// Module Properties
	this.title 				= "breadcrumb-buddy";
	this.author 			= "Angry Sam Productions, Inc.";
	this.webURL 			= "https://www.angrysam.com";
	this.description 		= "Handles breadcrumb navigation for ColdBox apps";
	this.version 			= "3.0.0";

	// Model Namespace
	this.modelNamespace		= "breadcrumb-buddy";

	// CF Mapping
	this.cfmapping			= "breadcrumb-buddy";

	// Dependencies
	this.dependencies 		= [];

    // Application helper
    this.applicationHelper 	= [ "helpers/Mixins.cfm" ];

	/**
	 * Configure Module
	 */
	function configure(){
		settings = {
            // Override view if desired
            "view" = "breadcrumbs/index",
            // Override view module if desired
            "viewModule" = "breadcrumb-buddy",
            // if no matching rule found, default to this event
            "defaultEvent": "main.index",
            // when true, errors thrown inside breadcrumb rules are rethrown after logging;
            // when false (default), they are logged and the page keeps rendering.
            // App-scoped only: a module contribution may not set this.
            "throwOnError": false,
            // How many parents a trail may climb before it gives up. This is a backstop
            // for a chain that cannot be trusted; a real trail is only a few levels deep.
            "maxParentDepth": 10,
            // Build each event's trail once per request and reuse it. One page commonly
            // asks for the same trail more than once (a visible bar plus a JSON-LD node),
            // and a rule's inputs do not change between the handler and the render.
            "cacheTrailsPerRequest": true,
            // The site's public origin for structured data, e.g. "https://example.com".
            // schema() and renderSchema() rebuild this site's links on it, so the data names
            // one address whatever host served the request. Empty uses the request's own
            // origin. It does not change the links in generate() or render().
            "schemaBaseUrl": "",
            // Event-Based breadcrumb rules
            "events" = {
                "main.index": function( trail, event, rc, prc ) {
                    trail.push( "Home", event.buildLink( "" ) );
                }
            },
            // Aliases for trail.parent() calls
            "aliases": {
                "home" = "main.index"
            },
            // The app's per-module overrides, keyed by module name. This is the ONLY way one
            // module's config can affect another: whatever you put here beats what that module
            // contributed for itself, key by key. Only view/viewModule/defaultEvent are read.
            //   "modules": { "myModule": { "view": "crumbs/compact", "viewModule": "" } }
            "modules": {}
		};

		// Keeps the breadcrumb registry in sync when modules load/unload
		interceptors = [
			{ class = "breadcrumb-buddy.interceptors.BreadcrumbAggregator" }
		];
	}

	/**
	 * Fired when the module is registered and activated.
	 */
	function onLoad(){

	}

	/**
	 * Fired when the module is unregistered and unloaded
	 */
	function onUnload(){

	}

}
