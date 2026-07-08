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

                // two crumbs: Home (from the root app config) and Widgets (from the module)
                var items = doc.select( "ol.breadcrumb li.breadcrumb-item" );
                expect( items ).toHaveLength( 2, "There should be exactly two breadcrumb items" );

                expect( items.get( 0 ).text() ).toBe( "Home" );
                expect( items.get( 1 ).text() ).toBe( "Widgets" );

                // the first crumb links home; the last crumb is active with no link
                expect( items.get( 0 ).select( "a" ).len() ).toBe( 1 );
                expect( items.get( 1 ).select( "a" ).len() ).toBe( 0 );
            } );

		} );
	}

}
