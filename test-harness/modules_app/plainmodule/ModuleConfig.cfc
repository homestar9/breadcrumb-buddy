/**
 * A module that contributes breadcrumb RULES and nothing else -- no view, no defaultEvent.
 *
 * It is the "I just want crumbs" case, and it proves two things:
 *   1. it inherits the app's view and the app's defaultEvent (no cascade to opt into)
 *   2. the app can still configure it from the outside, via
 *      moduleSettings[ "breadcrumb-buddy" ].modules.plainmodule -- see
 *      test-harness/config/modules/breadcrumb-buddy.cfc, which overrides its view.
 */
component {

	this.title      = "plainmodule";
	this.author     = "Angry Sam Productions, Inc.";
	this.entryPoint = "plainmodule";

	/**
	 * Configure Module
	 */
	function configure(){
		settings = {
			"breadcrumb-buddy" = {
				"events" = {
					"plainmodule:things.index" = function( trail, event, rc, prc ) {
						trail.parent( "home" )
							.push( "Things", event.buildLink( "plainmodule/things" ) );
					}
				}
			}
		};
	}

}
