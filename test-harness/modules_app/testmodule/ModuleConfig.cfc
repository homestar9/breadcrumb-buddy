/**
 * A sample module that CONTRIBUTES breadcrumb rules to breadcrumb-buddy.
 * It simulates a third-party module (like a CMS admin module) shipping its own
 * breadcrumbs by declaring the conventional "breadcrumb-buddy" settings key.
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
				"events" = {
					// exact rule; parents the ROOT APP's "home" alias (cross-module aliasing)
					"testmodule:widgets.index" = function( trail, event, rc, prc ) {
						trail.parent( "home" )
							.push( "Widgets", event.buildLink( "testmodule/widgets" ) );
					},
					// exact rule; parents this module's OWN "widgets" alias
					"testmodule:widgets.show" = function( trail, event, rc, prc ) {
						trail.parent( "widgets" )
							.push( prc.widget.name, event.buildLink( "testmodule/widgets/#prc.widget.id#" ) );
					},
					// regex rule; the root app defines the SAME pattern, which must win
					"testmodule:reports\..*" = function( trail, event, rc, prc ) {
						trail.parent( "home" )
							.push( "Module Reports", event.buildLink( "testmodule/reports" ) );
					}
				},
				"aliases" = {
					"widgets" = "testmodule:widgets.index"
				}
			}
		};
	}

}
