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

	// a rule written as a named function, not a closure
	function namedRule( trail, event, rc, prc ) {
		arguments.trail.push( "Named Rule" );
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

            // BCRUMB-5: on Adobe ColdFusion a closure that two threads call at the same
            // moment gives one call the other's arguments. A rule is one closure shared by
            // every request, so two pages rendering together swapped their breadcrumbs.
            it( "gives each call its own trail and prc when several threads run one closure rule at once", function() {
                makePublic( model, "executeRule" );

                // Threads get a copy of their attributes, so the shared objects travel in
                // the application scope: every thread must call the SAME closure.
                var key = "bcrumb5_#createUUID()#";
                application[ key ] = {
                    "model": model,
                    "wirebox": getWireBox(),
                    "context": controller.getRequestService().getContext(),
                    "match": {
                        "rule": function( trail, event, rc, prc ) {
                            // the pause makes the calls overlap
                            sleep( 5 );
                            trail.push( prc.name );
                        },
                        "pattern": "concurrent.rule",
                        "source": "spec"
                    }
                };

                var names = [];
                try {
                    for ( var t = 1; t <= 8; t++ ) {
                        var threadName = "#key#_#t#";
                        names.append( threadName );
                        thread name=threadName action="run" key=key t=t {
                            thread.wrong = 0;
                            thread.thrown = "";
                            try {
                                var shared = application[ attributes.key ];
                                for ( var i = 1; i <= 20; i++ ) {
                                    var crumbName = "thread #attributes.t# call #i#";
                                    var trail = shared.wirebox.getInstance( "BreadcrumbTrail@breadcrumb-buddy" );
                                    shared.model.executeRule(
                                        shared.match,
                                        trail,
                                        shared.context,
                                        {},
                                        { "name": crumbName },
                                        "concurrent.rule"
                                    );
                                    var crumbs = trail.getCrumbs();
                                    if ( crumbs.len() != 1 || crumbs[ 1 ].name != crumbName ) {
                                        thread.wrong++;
                                    }
                                }
                            } catch ( any e ) {
                                thread.thrown = e.message;
                            }
                        }
                    }
                    thread action="join" name=names.toList() timeout=60000;
                } finally {
                    application.delete( key );
                }

                // An expectation inside a thread never reaches TestBox, so check here.
                for ( var name in names ) {
                    var result = cfthread[ name ];
                    expect( result.status ).toBe( "COMPLETED", "#name# did not finish: #( result.keyExists( "error" ) ? result.error.message : "" )#" );
                    expect( result.thrown ).toBe( "", "#name# threw" );
                    expect( result.wrong ).toBe( 0, "#name# got another call's trail or prc" );
                }
            } );

            it( "runs a rule that is a named function", function() {
                try {
                    model.register( "runtime.named", namedRule );

                    var trail = model.generate( "runtime.named" );

                    expect( trail.len() ).toBe( 1 );
                    expect( trail[ 1 ].name ).toBe( "Named Rule" );
                } finally {
                    getInstance( "BreadcrumbRegistry@breadcrumb-buddy" ).clearRuntime();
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

            it( "keeps an empty link when a trail comes out of the per-request cache", function() {

                var first  = model.generate( "sections.page" );
                var second = model.generate( "sections.page" );

                for ( var trail in [ first, second ] ) {
                    expect( trail.len() ).toBe( 3 );
                    expect( trail[ 2 ].link ).toBe( "" );
                    expect( trail[ 3 ].link ).toBe( "" );
                }
            } );

            it( "renders a crumb with no link as text", function() {

                var doc = jSoup.parse( model.render( "sections.page" ) );
                var items = doc.select( "ol.breadcrumb li.breadcrumb-item" );

                expect( items ).toHaveLength( 3 );

                // Home is linked, the section label in the middle is not, and neither is
                // the current page
                expect( items.get( 0 ).select( "a" ) ).toHaveLength( 1 );
                expect( items.get( 1 ).select( "a" ) ).toHaveLength( 0 );
                expect( items.get( 1 ).text() ).toBe( "Section" );
                expect( items.get( 1 ).hasClass( "active" ) ).toBeFalse();
                expect( items.get( 2 ).select( "a" ) ).toHaveLength( 0 );
                expect( items.get( 2 ).hasClass( "active" ) ).toBeTrue();
            } );

            it( "renders a hand-built crumb with an empty or missing link as text", function() {

                var doc = jSoup.parse( model.render( breadcrumbs = [
                    { "name": "Home", "link": "/" },
                    { "name": "Empty", "link": "" },
                    { "name": "Missing" },
                    { "name": "Current", "link": "/current" }
                ] ) );
                var items = doc.select( "ol.breadcrumb li.breadcrumb-item" );

                expect( items.get( 0 ).select( "a" ).first().attr( "href" ) ).toBe( "/" );
                expect( items.get( 1 ).select( "a" ) ).toHaveLength( 0 );
                expect( items.get( 2 ).select( "a" ) ).toHaveLength( 0 );
                expect( items.get( 3 ).select( "a" ) ).toHaveLength( 0 );
            } );

            it( "prints a name holding markup as text", function() {

                var name = "R&D <b>Team</b>";
                var html = model.render( breadcrumbs = [
                    { "name": name, "link": "/research" },
                    { "name": name, "link": "" }
                ] );
                var doc = jSoup.parse( html );
                var items = doc.select( "ol.breadcrumb li.breadcrumb-item" );

                // the tags are visible as text and nothing was parsed as an element
                expect( doc.select( "ol.breadcrumb b" ) ).toHaveLength( 0 );
                expect( items.get( 0 ).text() ).toBe( name );
                expect( items.get( 1 ).text() ).toBe( name );
            } );

            it( "does not let a link close its own href attribute", function() {

                var link = '/x" onclick="alert(1)';
                var doc = jSoup.parse( model.render( breadcrumbs = [
                    { "name": "Home", "link": link },
                    { "name": "Current", "link": "" }
                ] ) );
                var anchor = doc.select( "ol.breadcrumb a" ).first();

                expect( anchor.hasAttr( "onclick" ) ).toBeFalse();
                expect( anchor.attr( "href" ) ).toBe( link );
            } );

            it( "prints a crumb whose link is not a web address as text", function() {

                var doc = jSoup.parse( model.render( breadcrumbs = [
                    { "name": "Script", "link": "javascript:alert(1)" },
                    { "name": "Tabbed", "link": "java" & chr( 9 ) & "script:alert(1)" },
                    { "name": "Mail", "link": "mailto:someone@example.com" },
                    { "name": "Path", "link": "/posts" },
                    { "name": "Host", "link": "//cdn.example.org/x" },
                    { "name": "Full", "link": "https://example.com/x" },
                    { "name": "Current", "link": "" }
                ] ) );
                var items = doc.select( "ol.breadcrumb li.breadcrumb-item" );

                expect( items ).toHaveLength( 7 );
                expect( items.get( 0 ).select( "a" ) ).toHaveLength( 0 );
                expect( items.get( 0 ).text() ).toBe( "Script" );
                expect( items.get( 1 ).select( "a" ) ).toHaveLength( 0 );
                expect( items.get( 2 ).select( "a" ) ).toHaveLength( 0 );
                expect( items.get( 3 ).select( "a" ).first().attr( "href" ) ).toBe( "/posts" );
                expect( items.get( 4 ).select( "a" ).first().attr( "href" ) ).toBe( "//cdn.example.org/x" );
                expect( items.get( 5 ).select( "a" ).first().attr( "href" ) ).toBe( "https://example.com/x" );
            } );

            it( "returns the trail as BreadcrumbList data", function() {

                var context = controller.getRequestService().getContext();
                context.setPrivateValue( "product", validData.product );

                var node = model.schema( "products.show" );

                expect( node[ "@type" ] ).toBe( "BreadcrumbList" );
                expect( node.keyExists( "@context" ) ).toBeFalse();
                expect( node.keyExists( "@id" ) ).toBeFalse();
                expect( node.itemListElement ).toHaveLength( 3 );
                expect( node.itemListElement[ 1 ].name ).toBe( "Home" );
                expect( node.itemListElement[ 3 ].name ).toBe( validData.product.name );
                expect( node.itemListElement[ 3 ].item ).toBe( context.buildLink( "products.#validData.product.slug#." ) );
            } );

            it( "defaults schema data to the current event", function() {

                var node = model.schema();

                expect( node.itemListElement ).toHaveLength( 1 );
                expect( node.itemListElement[ 1 ].name ).toBe( "Home" );
            } );

            it( "leaves item out of the data for a crumb with no link", function() {

                var node = model.schema( "sections.page" );

                expect( node.itemListElement[ 1 ].keyExists( "item" ) ).toBeTrue();
                expect( node.itemListElement[ 2 ].keyExists( "item" ) ).toBeFalse();
                expect( node.itemListElement[ 3 ].keyExists( "item" ) ).toBeFalse();
            } );

            it( "rebuilds this site's links on a base address passed to schema()", function() {

                var node = model.schema(
                    eventName = "products.index",
                    baseUrl = "https://example.com",
                    pageUrl = "/products/"
                );

                expect( node[ "@id" ] ).toBe( "https://example.com/products/##breadcrumb" );
                expect( left( node.itemListElement[ 1 ].item, 20 ) ).toBe( "https://example.com/" );
                expect( left( node.itemListElement[ 2 ].item, 20 ) ).toBe( "https://example.com/" );
            } );

            it( "uses the schemaBaseUrl setting when no base address is passed", function() {

                var settings = getInstance( dsl = "coldbox:moduleSettings:breadcrumb-buddy" );
                settings.schemaBaseUrl = "https://configured.example";

                try {
                    var node = model.schema( "products.index" );
                    expect( left( node.itemListElement[ 2 ].item, 27 ) ).toBe( "https://configured.example/" );
                } finally {
                    settings.schemaBaseUrl = "";
                }
            } );

            it( "builds schema data from crumbs passed in place of the trail", function() {

                var node = model.schema(
                    breadcrumbs = [
                        { "name": "Home", "link": "/" },
                        { "name": "Something Special", "link": "" }
                    ],
                    baseUrl = "https://example.com"
                );

                expect( node.itemListElement ).toHaveLength( 2 );
                expect( node.itemListElement[ 1 ].item ).toBe( "https://example.com/" );
                expect( node.itemListElement[ 2 ].keyExists( "item" ) ).toBeFalse();
            } );

            it( "renders the trail as a JSON-LD script tag", function() {

                var tag = model.renderSchema( eventName = "products.index", baseUrl = "https://example.com" );

                expect( tag ).toInclude( '<script type="application/ld+json">' );
                expect( tag ).toInclude( '"@context":"https:' );
                expect( tag ).toInclude( '"@type":"BreadcrumbList"' );
                expect( tag ).toInclude( '"name":"Products"' );
            } );

            it( "returns nothing from schema() and renderSchema() for an empty trail", function() {

                // boom.index throws before it pushes anything
                expect( model.schema( "boom.index" ) ).toBeEmpty();
                expect( model.renderSchema( "boom.index" ) ).toBe( "" );
                expect( model.renderSchema( breadcrumbs = [] ) ).toBe( "" );
            } );

            it( "runs a rule once when a page renders both the trail and its schema data", function() {

                var counter = { runs: 0 };

                try {
                    model.register( "counted.both", function( trail, event, rc, prc ) {
                        counter.runs++;
                        trail.push( "Counted" );
                    } );

                    model.render( "counted.both" );
                    model.schema( "counted.both" );
                    model.renderSchema( "counted.both" );

                    expect( counter.runs ).toBe( 1 );
                } finally {
                    getInstance( "BreadcrumbRegistry@breadcrumb-buddy" ).clearRuntime();
                }
            } );

		} );
	}

}
