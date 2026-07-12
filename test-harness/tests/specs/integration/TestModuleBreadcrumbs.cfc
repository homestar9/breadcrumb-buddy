/**
 * Integration test proving a module-contributed breadcrumb rule works end-to-end:
 * the testmodule declares its rules in its own ModuleConfig, the event executes,
 * and the rendered HTML contains the expected trail.
 */
component extends="tests.resources.BaseIntegrationSpec" appMapping="root" {

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll(){
		super.beforeAll();
	}

	function afterAll(){
		super.afterAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run(){
		describe( "Module-contributed breadcrumbs", function(){
			beforeEach( function( currentSpec ){
                setup();
                model = getInstance( "BreadcrumbService@breadcrumb-buddy" );
            } );

            it( "renders breadcrumbs for a module event end-to-end", function() {

                var event = execute( event = "testmodule:widgets.index", renderResults = true );
                var html = model.render();

                var doc = jSoup.parse( html );

                // testmodule scopes its own view to itself, so its screens render in ITS
                // template -- and the trail still crosses the boundary into the app's "home"
                var items = doc.select( "nav.testmodule-crumbs li" );
                expect( items ).toHaveLength( 2, "There should be exactly two breadcrumb items" );

                expect( items.get( 0 ).text() ).toBe( "Home" );
                expect( items.get( 1 ).text() ).toBe( "Widgets" );
            } );

            it( "leaves an app event rendering in the app's own template", function() {

                // the regression lock: a module scoping a view to itself must not drag the
                // rest of the site into that module's template
                var event = execute( event = "main.index", renderResults = true );
                var html = model.render();

                var doc = jSoup.parse( html );

                expect( doc.select( "nav.testmodule-crumbs" ) ).toHaveLength( 0 );

                var items = doc.select( "ol.breadcrumb li.breadcrumb-item" );
                expect( items ).toHaveLength( 1 );
                expect( items.get( 0 ).text() ).toBe( "Home" );
            } );

		} );
	}

}
