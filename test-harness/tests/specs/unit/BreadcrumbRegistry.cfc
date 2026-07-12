component extends="coldbox.system.testing.BaseTestCase" appMapping="root" {

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll(){
		super.beforeAll();
		setup();
	}

	function afterAll(){
		// don't leak runtime registrations into other test bundles
		getInstance( "BreadcrumbRegistry@breadcrumb-buddy" ).clearRuntime();
		super.afterAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run(){
		describe( "Breadcrumb Registry", function(){
			beforeEach( function( currentSpec ){
                model = getInstance( "BreadcrumbRegistry@breadcrumb-buddy" );
                model.clearRuntime();
            } );

            it( "can be created", function() {
                expect( model ).toBeComponent();
                expect( model ).toBeInstanceOf( "BreadcrumbRegistry" );
            } );

            it( "builds lazily and rebuilds after invalidation", function() {
                model.invalidate();
                expect( model.isDirty() ).toBeTrue();

                // any lookup triggers the build
                model.findRule( "main.index" );
                expect( model.isDirty() ).toBeFalse();
            } );

            it( "finds exact rules before regex rules", function() {
                // "products.show" is an exact key AND matches the "products\..*" regex
                var match = model.findRule( "products.show" );
                expect( match ).notToBeEmpty();
                expect( match.pattern ).toBe( "products.show" );

                // no exact key for this one, so the regex must catch it
                var regexMatch = model.findRule( "products.list" );
                expect( regexMatch ).notToBeEmpty();
                expect( regexMatch.pattern ).toBe( "products\..*" );
            } );

            it( "anchors regex patterns so they cannot substring-match", function() {
                // "legal\..*" matches legal.terms...
                expect( model.findRule( "legal.terms" ) ).notToBeEmpty();
                // ...but NOT illegal.terms (unanchored reFind would have matched)
                expect( model.findRule( "illegal.terms" ) ).toBeEmpty();
            } );

            it( "does not substring-match exact keys", function() {
                model.register( "zzz", function( trail, event, rc, prc ) {
                    trail.push( "Zzz" );
                } );

                expect( model.findRule( "zzz" ) ).notToBeEmpty();
                // the old unanchored matcher would have matched this
                expect( model.findRule( "zzz.index" ) ).toBeEmpty();
            } );

            it( "discovers rules contributed by other modules", function() {
                var match = model.findRule( "testmodule:widgets.index" );
                expect( match ).notToBeEmpty();
                expect( match.source ).toBe( "testmodule" );
            } );

            it( "lets the app config win over module contributions", function() {
                // both the app config and testmodule define "testmodule:reports\..*"
                var match = model.findRule( "testmodule:reports.annual" );
                expect( match ).notToBeEmpty();
                expect( match.source ).toBe( "global" );
            } );

            it( "aggregates aliases from the app and modules", function() {
                expect( model.resolveAlias( "home" ) ).toBe( "main.index" );
                expect( model.resolveAlias( "testmodule:widgets" ) ).toBe( "testmodule:widgets.index" );
                // unknown aliases resolve to themselves
                expect( model.resolveAlias( "iamnotanalias" ) ).toBe( "iamnotanalias" );
            } );

            it( "lets runtime registrations win over everything and survive rebuilds", function() {
                model.register( "main.index", function( trail, event, rc, prc ) {
                    trail.push( "Runtime Home" );
                } );

                expect( model.findRule( "main.index" ).source ).toBe( "runtime" );

                // runtime rules survive an invalidation/rebuild
                model.invalidate();
                expect( model.findRule( "main.index" ).source ).toBe( "runtime" );

                // and clearing them restores the configured rule
                model.clearRuntime();
                expect( model.findRule( "main.index" ).source ).toBe( "global" );
            } );

            it( "registers aliases at runtime", function() {
                model.registerAlias( "runtimehome", "main.index" );
                expect( model.resolveAlias( "runtimehome" ) ).toBe( "main.index" );
            } );

            it( "returns the default rule", function() {
                var match = model.getDefaultRule();
                expect( match ).notToBeEmpty();
                expect( match.pattern ).toBe( "main.index" );
            } );

		} );
	}

}
