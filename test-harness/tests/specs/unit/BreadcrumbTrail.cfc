component extends="coldbox.system.testing.BaseTestCase" appMapping="root" {

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll(){
		super.beforeAll();
		setup();
	}

	function afterAll(){
		super.afterAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run(){
		describe( "Breadcrumb Trail", function(){
			beforeEach( function( currentSpec ){
                model = getInstance( "BreadcrumbTrail@breadcrumb-buddy" );
            } );

            it( "can be created", function() {
                expect( model ).toBeComponent();
                expect( model ).toBeInstanceOf( "BreadcrumbTrail" );
            } );

            it( "can push crumbs to the trail", function() {
                
                var validData = {
                    name = "Test",
                    link = "/test"
                }   
                
                model.push( validData.name, validData.link );

                var trail = model.getCrumbs();

                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 1 );
                expect( trail[ 1 ].link ).toBe( validData.link );
                expect( trail[ 1 ].name ).toBe( validData.name );
            } );

            it( "stores an empty link for a crumb pushed with no link", function() {

                model.push( "No Link" )
                    .push( "Empty Link", "" )
                    .push( "Linked", "/linked" );

                var trail = model.getCrumbs();

                // An empty link is the one sign that a crumb has no link. It used to be
                // replaced with the app's root address, which reads as a link to home.
                expect( trail[ 1 ].link ).toBe( "" );
                expect( trail[ 2 ].link ).toBe( "" );
                expect( trail[ 3 ].link ).toBe( "/linked" );
                expect( trail[ 1 ].keyList().listSort( "textnocase" ) ).toBe( "link,name" );
            } );

            it( "keeps an empty link on a crumb that comes through a parent", function() {

                model.parent( "sections.page" );

                var trail = model.getCrumbs();

                expect( trail.len() ).toBe( 3 );
                expect( len( trail[ 1 ].link ) ).toBeGT( 0 );
                expect( trail[ 2 ].name ).toBe( "Section" );
                expect( trail[ 2 ].link ).toBe( "" );
                expect( trail[ 3 ].link ).toBe( "" );
            } );

            it( "can prepend parents to the trail", function() {
                
                var context = controller.getRequestService().getContext();
                var product = { id: 1, slug: "test", name: "Test Product" };
                context.setPrivateValue( "product", product );

                model.parent( "products.show" );

                trail = model.getCrumbs();

                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 3 );
                expect( trail[ 1 ].name ).toBe( "Home" );
                expect( trail[ 2 ].name ).toBe( "Products" );
                expect( trail[ 3 ].name ).toBe( product.name );
            } );

            it( "keeps its own visited list when a parent chain climbs past it", function() {

                var context = controller.getRequestService().getContext();
                var product = { id: 1, slug: "test", name: "Test Product" };
                context.setPrivateValue( "product", product );

                model.setVisited( { "start.here": true } );
                model.parent( "products.show" );

                // Each step down the climb works on its own copy, so the ancestors that
                // products.show and products.index walked through never come back up to
                // this trail. Sharing one list is what let a legal chain look circular.
                var visited = model.getVisited();
                expect( visited.keyExists( "start.here" ) ).toBeTrue();
                expect( visited.keyExists( "products.show" ) ).toBeFalse();
                expect( visited.keyExists( "products.index" ) ).toBeFalse();
                expect( visited.keyExists( "main.index" ) ).toBeFalse();
            } );

            it( "stops and returns nothing when a parent chain revisits an event", function() {

                model.setVisited( { "products.index": true } );
                model.parent( "products.index" );

                // The climb stops instead of throwing, so a rule that calls parent() keeps
                // whatever it pushed. Nothing was prepended because that branch is empty.
                expect( model.getCrumbs() ).toBeArray();
                expect( model.getCrumbs().len() ).toBe( 0 );
            } );

            it( "throws on a revisited event when throwOnError is true", function() {

                var settings = getInstance( dsl = "coldbox:moduleSettings:breadcrumb-buddy" );
                settings.throwOnError = true;
                model.setVisited( { "products.index": true } );

                try {
                    expect( function() {
                        model.parent( "products.index" );
                    } ).toThrow( "BreadcrumbBuddy.CircularParentException" );
                } finally {
                    settings.throwOnError = false;
                }
            } );


		} );
	}

}
