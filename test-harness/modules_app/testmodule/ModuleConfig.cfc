/**
 * A sample module that CONTRIBUTES breadcrumb rules to breadcrumb-buddy.
 * It simulates a third-party module (like a CMS admin module) shipping its own
 * breadcrumbs by declaring the conventional "breadcrumb-buddy" settings key.
 *
 * It also scopes a `view` and a `defaultEvent` to itself: its screens render in its
 * own template, and an unmapped screen of ITS OWN lands on its own dashboard crumb
 * rather than the app's home crumb. Neither of those changes anything for the app.
 *
 * Note: this module loads BEFORE breadcrumb-buddy in the test harness, which
 * deliberately exercises the worst-case load order for contribution discovery.
 */
component {

	this.title      = "testmodule";
	this.author     = "Angry Sam Productions, Inc.";
	this.entryPoint = "testmodule";

	/**
	 * Configure Module
	 */
	function configure(){
		settings = {
			// Breadcrumb contributions discovered by breadcrumb-buddy
			"breadcrumb-buddy" = {
				// Our screens render in OUR template. `viewModule` would default to
				// "testmodule" on its own; it is spelled out here for clarity.
				"view" = "breadcrumbs/index",
				"viewModule" = "testmodule",
				// ...and an unmapped screen of ours falls back to our dashboard, not the app's home
				"defaultEvent" = "testmodule:dashboard.index",
				"events" = {
					// exact rule; parents the ROOT APP's "home" alias (cross-module aliasing)
					"testmodule:widgets.index" = function( trail, event, rc, prc ) {
						trail.parent( "home" )
							.push( "Widgets", event.buildLink( "testmodule/widgets" ) );
					},
					// exact rule; parents this module's OWN alias
					"testmodule:widgets.show" = function( trail, event, rc, prc ) {
						trail.parent( "testmodule:widgets" )
							.push( prc.widget.name, event.buildLink( "testmodule/widgets/#prc.widget.id#" ) );
					},
					// regex rule; the root app defines the SAME pattern, which must win
					"testmodule:reports\..*" = function( trail, event, rc, prc ) {
						trail.parent( "home" )
							.push( "Module Reports", event.buildLink( "testmodule/reports" ) );
					},
					// where this module's unmapped screens land (see defaultEvent above)
					"testmodule:dashboard.index" = function( trail, event, rc, prc ) {
						trail.parent( "home" )
							.push( "Module Dashboard", event.buildLink( "testmodule" ) );
					}
				},
				"aliases" = {
					// prefixed with the module name, so it can never collide with the app's
					// aliases or another module's
					"testmodule:widgets" = "testmodule:widgets.index"
				}
			}
		};
	}

}
