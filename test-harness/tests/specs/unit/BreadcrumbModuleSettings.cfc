/**
 * Locks down per-module settings: a module can scope a `view`, a `viewModule` and a
 * `defaultEvent` to its OWN events, and can never change what the app does.
 *
 * The fixtures live in test-harness/modules_app:
 *   testmodule  - contributes its own view + defaultEvent
 *   plainmodule - contributes rules only; the APP overrides its view from the outside
 *   badmodule   - contributes illegal/unknown keys, which must be ignored + warned
 * ...plus the app's own settings in test-harness/config/modules/breadcrumb-buddy.cfc.
 */
component extends="coldbox.system.testing.BaseTestCase" appMapping="root" {

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll(){
		super.beforeAll();
		setup();
	}

	function afterAll(){
		getInstance( "BreadcrumbRegistry@breadcrumb-buddy" ).clearRuntime();
		super.afterAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run(){
		describe( "Per-module breadcrumb settings", function(){

			beforeEach( function( currentSpec ){
				registry = getInstance( "BreadcrumbRegistry@breadcrumb-buddy" );
				service  = getInstance( "BreadcrumbService@breadcrumb-buddy" );
				registry.clearRuntime();
			} );

			describe( "resolution", function(){

				it( "gives an app event the app's own settings", function(){
					var resolved = registry.getModuleSettings( "main.index" );

					expect( resolved.view ).toBe( "breadcrumbs/index" );
					expect( resolved.viewModule ).toBe( "breadcrumb-buddy" );
					expect( resolved.defaultEvent ).toBe( "main.index" );
				} );

				it( "lets a module scope its own settings to its own events", function(){
					var resolved = registry.getModuleSettings( "testmodule:widgets.index" );

					expect( resolved.viewModule ).toBe( "testmodule" );
					expect( resolved.defaultEvent ).toBe( "testmodule:dashboard.index" );
				} );

				it( "leaves the app's settings alone when a module scopes its own", function(){
					// the very bug this release fixes: testmodule sets a defaultEvent, and the
					// app's default must be completely unaffected by it
					expect( registry.getModuleSettings( "main.index" ).defaultEvent ).toBe( "main.index" );
				} );

				it( "falls back to the app's settings for a module that scoped nothing", function(){
					var resolved = registry.getModuleSettings( "plainmodule:things.index" );

					// plainmodule never asked for a defaultEvent, so it inherits the app's
					expect( resolved.defaultEvent ).toBe( "main.index" );
				} );

				it( "falls back to the app's settings for a module nobody has heard of", function(){
					var resolved = registry.getModuleSettings( "ghostmodule:nothing.here" );

					expect( resolved.view ).toBe( "breadcrumbs/index" );
					expect( resolved.defaultEvent ).toBe( "main.index" );
				} );

				it( "lets the app override a module from the outside", function(){
					// the app points plainmodule at one of ITS views, and plainmodule never
					// asked for a view at all
					var resolved = registry.getModuleSettings( "plainmodule:things.index" );

					expect( resolved.view ).toBe( "breadcrumbs/hostoverride" );
					expect( resolved.viewModule ).toBe( "" );
				} );

				it( "gives the app the last word over what a module asked for", function(){
					// badmodule asked for "badmodule:nowhere.index"; the app takes it back
					var resolved = registry.getModuleSettings( "badmodule:stuff.index" );

					expect( resolved.defaultEvent ).toBe( "main.index" );
				} );

			} );

			describe( "default rules", function(){

				it( "sends an unmapped MODULE event to that module's own default", function(){
					var match = registry.getDefaultRule( "testmodule:iamnotmapped.index" );

					expect( match ).notToBeEmpty();
					expect( match.pattern ).toBe( "testmodule:dashboard.index" );
				} );

				it( "sends an unmapped APP event to the app's default", function(){
					var match = registry.getDefaultRule( "iamnotmapped.index" );

					expect( match ).notToBeEmpty();
					expect( match.pattern ).toBe( "main.index" );
				} );

				it( "still answers with the app's default when called with no event", function(){
					expect( registry.getDefaultRule().pattern ).toBe( "main.index" );
				} );

				it( "generates a module's fallback trail without touching the app's", function(){
					// unmapped module event -> the module's dashboard crumb
					var moduleTrail = service.generate( "testmodule:iamnotmapped.index" );
					expect( moduleTrail.len() ).toBe( 2 );
					expect( moduleTrail[ 2 ].name ).toBe( "Module Dashboard" );

					// unmapped app event -> still just the app's home crumb
					var appTrail = service.generate( "iamnotmapped.index" );
					expect( appTrail.len() ).toBe( 1 );
					expect( appTrail[ 1 ].name ).toBe( "Home" );
				} );

			} );

			describe( "rendering", function(){

				it( "renders a module's trail in that module's own template", function(){
					var html = service.render( eventName = "testmodule:widgets.index" );

					expect( html ).toInclude( "testmodule-crumbs" );
					expect( html ).toInclude( "Widgets" );
				} );

				it( "renders an app trail in the app's template", function(){
					var html = service.render( eventName = "main.index" );

					expect( html ).notToInclude( "testmodule-crumbs" );
					expect( html ).toInclude( "breadcrumb" );
				} );

				it( "renders a module the app overrode in the app's chosen template", function(){
					var html = service.render( eventName = "plainmodule:things.index" );

					expect( html ).toInclude( "host-override-crumbs" );
					expect( html ).toInclude( "Things" );
				} );

				it( "lets an explicit view argument beat every setting", function(){
					var html = service.render(
						eventName  = "testmodule:widgets.index",
						view       = "breadcrumbs/hostoverride",
						viewModule = ""
					);

					expect( html ).toInclude( "host-override-crumbs" );
					expect( html ).notToInclude( "testmodule-crumbs" );
				} );

			} );

			describe( "contribution validation", function(){

				it( "ignores app-scoped and unknown keys a module tries to contribute", function(){
					var scoped = registry.getSnapshot().moduleSettings[ "badmodule" ];

					// badmodule declared throwOnError + iAmNotAThing; neither is carried
					expect( scoped ).notToHaveKey( "throwOnError" );
					expect( scoped ).notToHaveKey( "iAmNotAThing" );
					// and the app's real setting is untouched
					expect( getInstance( dsl = "coldbox:moduleSettings:breadcrumb-buddy" ).throwOnError ).toBeFalse();
				} );

				it( "warns about every bad key rather than swallowing it", function(){
					// this is the whole point of the release: a contribution key that
					// breadcrumb-buddy will not act on must SAY so
					var spyLogger = createStub().$( "warn" ).$( "info" );
					var probe     = prepareMock( registry );
					var realLogger = probe.$getProperty( name = "logger", scope = "variables" );

					try {
						probe.$property( propertyName = "logger", mock = spyLogger );
						probe.invalidate();
						probe.findRule( "main.index" ); // any lookup forces the rebuild

						var warnings = serializeJSON( spyLogger.$callLog().warn );

						// app-scoped key a module may not set
						expect( warnings ).toInclude( "throwOnError" );
						// key breadcrumb-buddy does not read at all
						expect( warnings ).toInclude( "iAmNotAThing" );
						// alias not prefixed with the contributing module's name
						expect( warnings ).toInclude( "dashboard" );
					} finally {
						// the registry is a SINGLETON: put the real logger back or every
						// bundle after this one runs with a stub
						probe.$property( propertyName = "logger", mock = realLogger );
						probe.invalidate();
					}
				} );

			} );

		} );
	}

}
