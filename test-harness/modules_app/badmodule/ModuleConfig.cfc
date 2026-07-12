/**
 * A module that contributes badly. Every mistake here used to be swallowed in silence;
 * each one now produces a warning and is ignored, and the specs lock that in.
 *
 * 1. `throwOnError` -- app-scoped. A module must not be able to turn the HOST's exception
 *    behavior on. Ignored + warned.
 * 2. `iAmNotAThing` -- not a key breadcrumb-buddy reads at all. Ignored + warned.
 * 3. a bare `dashboard` alias -- aliases are one global namespace, so an unprefixed name
 *    is really a claim on the whole app. Registered (the app still wins collisions), but
 *    warned, because it is almost never what the author meant.
 * 4. a `defaultEvent` the APP overrides right back (see the harness's `modules.badmodule`
 *    override) -- proving the app always gets the last word over a module.
 */
component {

	this.title      = "badmodule";
	this.author     = "Angry Sam Productions, Inc.";
	this.entryPoint = "badmodule";

	/**
	 * Configure Module
	 */
	function configure(){
		settings = {
			"breadcrumb-buddy" = {
				// app-scoped: ignored + warned
				"throwOnError" = true,
				// not a real key: ignored + warned
				"iAmNotAThing" = "nope",
				// the app overrides this back to its own default
				"defaultEvent" = "badmodule:nowhere.index",
				"events" = {
					"badmodule:stuff.index" = function( trail, event, rc, prc ) {
						trail.parent( "home" )
							.push( "Stuff", event.buildLink( "badmodule/stuff" ) );
					}
				},
				"aliases" = {
					// unprefixed: registered, but warned
					"dashboard" = "badmodule:stuff.index"
				}
			}
		};
	}

}
