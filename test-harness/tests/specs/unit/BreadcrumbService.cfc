component extends="tests.resources.BaseIntegrationSpec" appMapping="root" {

    variables.validData = {
        product: { id: 1, slug: "test", name: "Test Product" },
        widget: { id: 1, name: "Flux Capacitor" }
    };
    
    /*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll(){
		super.beforeAll();
	}

	function afterAll(){
		super.afterAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run(){
		describe( "Breadcrumb Service", function(){
			beforeEach( function( currentSpec ){
                setup();
                model = getInstance( "BreadcrumbService@breadcrumb-buddy" );

                // TestBox runs every spec inside one HTTP request, so the per-request
                // trail cache would otherwise carry from one spec into the next. Clearing
                // it here makes each spec behave like its own page request.
                request.delete( "$breadcrumbBuddyTrails" );
            } );

            it( "can be created", function() {
                expect( model ).toBeComponent();
                expect( model ).toBeInstanceOf( "BreadcrumbService" );
            } );

            it( "can generate breadcrumbs", function() {
                var context = controller.getRequestService().getContext();
                var trail = model.generate();

                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 1 );
                expect( trail[ 1 ].link ).toBe( context.buildLink( "" ) );
                expect( trail[ 1 ].name ).toBe( "Home" );
            } );

            it( "can generate breadcrumbs with a custom event", function() {
                
                var context = controller.getRequestService().getContext();
                context.setPrivateValue( "product", validData.product );
                
                var trail = model.generate( "products.show" );

                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 3 );
                expect( trail[ 1 ].link ).toBe( context.buildLink( "" ) );
                expect( trail[ 1 ].name ).toBe( "Home" );
                expect( trail[ 2 ].link ).toBe( context.buildLink( "products." ) );
                expect( trail[ 2 ].name ).toBe( "Products" );
                expect( trail[ 3 ].link ).toBe( context.buildLink( "products.#validData.product.slug#." ) );
                expect( trail[ 3 ].name ).toBe( validData.product.name );
            } );

            it( "can generate breadcrumbs from module-contributed rules", function() {

                var context = controller.getRequestService().getContext();
                context.setPrivateValue( "widget", validData.widget );

                var trail = model.generate( "testmodule:widgets.show" );

                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 3 );
                expect( trail[ 1 ].name ).toBe( "Home" );
                expect( trail[ 2 ].name ).toBe( "Widgets" );
                expect( trail[ 3 ].name ).toBe( validData.widget.name );
            } );

            it( "can resolve aliases contributed by modules", function() {

                var trail = model.generate( "testmodule:widgets" );

                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 2 );
                expect( trail[ 1 ].name ).toBe( "Home" );
                expect( trail[ 2 ].name ).toBe( "Widgets" );
            } );

            it( "can match regex rules with anchoring", function() {

                // matches the "legal\..*" pattern
                var trail = model.generate( "legal.terms" );
                expect( trail.len() ).toBe( 2 );
                expect( trail[ 2 ].name ).toBe( "Legal" );

                // must NOT substring-match; falls back to the default rule
                var fallbackTrail = model.generate( "illegal.terms" );
                expect( fallbackTrail.len() ).toBe( 1 );
                expect( fallbackTrail[ 1 ].name ).toBe( "Home" );
            } );

            it( "logs and keeps rendering when a rule fails and throwOnError is false", function() {

                var trail = model.generate( "boom.index" );

                // the rule threw before pushing anything, but the page survives
                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 0 );
            } );

            it( "rethrows rule errors when throwOnError is true", function() {

                var settings = getInstance( dsl = "coldbox:moduleSettings:breadcrumb-buddy" );
                settings.throwOnError = true;

                try {
                    expect( function() {
                        model.generate( "boom.index" );
                    } ).toThrow( "Boom" );
                } finally {
                    settings.throwOnError = false;
                }
            } );

            it( "guards against circular parent chains without hanging", function() {

                // cycles.a parents cycles.b which parents cycles.a again
                var trail = model.generate( "cycles.a" );

                // The loop is cut where it closes and logged as a warning. Everything the
                // rules built before that point is kept, so the page keeps a usable trail
                // instead of losing every crumb to a thrown error.
                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 2 );
                expect( trail[ 1 ].name ).toBe( "Cycle B" );
                expect( trail[ 2 ].name ).toBe( "Cycle A" );
            } );

            it( "does not mistake a shared ancestor for a circular chain", function() {

                // diamond.leaf climbs two branches and both end at home. Nothing here is
                // circular, but one shared visited list used to report it as a loop as
                // soon as the second branch reached main.index.
                var trail = model.generate( "diamond.leaf" );

                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 5 );

                var names = trail.map( function( crumb ) {
                    return crumb.name;
                } );

                expect( names ).toInclude( "Left" );
                expect( names ).toInclude( "Right" );

                // the leaf's own crumb is the tell: a thrown guard would abort the rule
                // before it ran, and this would be missing
                expect( names[ names.len() ] ).toBe( "Leaf" );
            } );

            it( "builds a full trail every time it is asked, not just the first time", function() {

                // One page can ask for the same trail more than once: a visible bar and a
                // JSON-LD node. Each answer must be complete.
                var first  = model.generate( "products.index" );
                var second = model.generate( "products.index" );

                expect( first.len() ).toBe( 2 );
                expect( second.len() ).toBe( 2 );
                expect( second[ 1 ].name ).toBe( "Home" );
                expect( second[ 2 ].name ).toBe( "Products" );
            } );

            it( "runs a rule once per request when cacheTrailsPerRequest is on", function() {

                // a struct, so the closure and this spec share one counter by reference
                var counter = { runs: 0 };

                model.register( "counted.index", function( trail, event, rc, prc ) {
                    counter.runs++;
                    trail.push( "Counted" );
                } );

                model.generate( "counted.index" );
                model.generate( "counted.index" );

                expect( counter.runs ).toBe( 1 );
            } );

            it( "edits to a returned trail cannot change what the next caller gets", function() {

                var first = model.generate( "products.index" );
                first.append( { "name": "Injected", "link": "/nope" } );

                expect( model.generate( "products.index" ).len() ).toBe( 2 );
            } );

            it( "surfaces circular parent chains when throwOnError is true", function() {

                var settings = getInstance( dsl = "coldbox:moduleSettings:breadcrumb-buddy" );
                settings.throwOnError = true;

                try {
                    expect( function() {
                        model.generate( "cycles.a" );
                    } ).toThrow( "BreadcrumbBuddy.CircularParentException" );
                } finally {
                    settings.throwOnError = false;
                }
            } );

            it( "can register rules at runtime", function() {

                try {
                    model.register( "runtime.hello", function( trail, event, rc, prc ) {
                        trail.push( "Hello Runtime" );
                    } );

                    var trail = model.generate( "runtime.hello" );

                    expect( trail.len() ).toBe( 1 );
                    expect( trail[ 1 ].name ).toBe( "Hello Runtime" );
                } finally {
                    getInstance( "BreadcrumbRegistry@breadcrumb-buddy" ).clearRuntime();
                }
            } );

            it( "can generate default breadcrumbs when passed an unknown event", function() {
                
                var context = controller.getRequestService().getContext();
                var trail = model.generate( "idontexist.show" );

                expect( trail ).toBeArray();
                expect( trail.len() ).toBe( 1 );
                expect( trail[ 1 ].link ).toBe( context.buildLink( "" ) );
                expect( trail[ 1 ].name ).toBe( "Home" );
            } );

            it( "can render breadcrumb HTML", function() {

                var context = controller.getRequestService().getContext();
                context.setPrivateValue( "product", validData.product );
                
                var trail = model.render( "products.show" );

                var doc = jSoup.parse( trail );

                // should have a top-level nav element with aria-label attribute
                var nav = doc.select("nav[aria-label=breadcrumb]");
                expect( nav ).toHaveLength(1, "Nav element with aria-label='breadcrumb' should exist");
                expect( nav.first().tagName() ).toBe("nav", "Top-level element should be nav" );

                // should have three breadcrumb items in li elements
                var items = doc.select("ol.breadcrumb li.breadcrumb-item");
                expect(items).toHaveLength(3, "There should be exactly three breadcrumb items");

                items.each(function(item, index) {
                    expect(item.tagName()).toBe("li", "Breadcrumb item " & (index + 1) & " should be an li element");
                });

                // get the root of the URL for testing
                var baseHref = context.buildLink( "" );

                // should have correct links for breadcrumb items
                var expectedLinks = [
                    baseHref,
                    baseHref & "products/",
                    "" // Last item has no link as it's active
                ];
                var items = doc.select("ol.breadcrumb li.breadcrumb-item");
                
                items.each(function(item, index) {
                    var link = item.select("a");
                    if ( link.len() ) {
                        link = link.first();
                    } else {
                        link = "";
                    }
                    if (index <= 2) {
                        expect(link).notToBeNull("Item " & (index + 1) & " should have a link");
                        expect(link.attr("href")).toBe(expectedLinks[index], "Item " & (index + 1) & " link should match");
                    } else {
                        expect(link).toBe("", "Last item should not have a link. It was #link#");
                    }
                });

                // should have correct text for breadcrumb items
                var expectedText = [ "Home", "Products", validData.product.name ];
                var items = doc.select("ol.breadcrumb li.breadcrumb-item");
                
                items.each(function(item, index) {
                    var text = item.text();
                    expect(text).toBe(expectedText[index], "Item " & (index + 1) & " text should be " & expectedText[index]);
                });

            } );

		} );
	}

}
