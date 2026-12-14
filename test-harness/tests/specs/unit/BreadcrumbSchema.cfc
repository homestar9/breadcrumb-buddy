/**
 * Specs for the schema.org BreadcrumbList builder. The builder never touches the request,
 * so every case here passes in its own crumbs, base address and request root.
 */
component extends="coldbox.system.testing.BaseTestCase" appMapping="root" {

	variables.REQUEST_ROOT = "http://localhost:60320/";
	variables.BASE_URL = "https://example.com";
	variables.TAG_OPEN = '<script type="application/ld+json">';
	variables.TAG_CLOSE = '</script>';

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll(){
		super.beforeAll();
		setup();
	}

	function afterAll(){
		super.afterAll();
	}

	/**
	 * itemFor
	 * Builds a one-crumb trail with the given link and returns its ListItem, so a spec can
	 * look at how a single link was converted.
	 */
	private struct function itemFor( required string link, string baseUrl = variables.BASE_URL, string requestRoot = variables.REQUEST_ROOT ){
		var node = model.build(
			crumbs = [ { "name": "Crumb", "link": arguments.link } ],
			baseUrl = arguments.baseUrl,
			requestRoot = arguments.requestRoot
		);
		return node.itemListElement[ 1 ];
	}

	/**
	 * jsonOf
	 * Returns the JSON text inside a script tag from toScriptTag().
	 */
	private string function jsonOf( required string tag ){
		return mid( arguments.tag, len( variables.TAG_OPEN ) + 1, len( arguments.tag ) - len( variables.TAG_OPEN ) - len( variables.TAG_CLOSE ) );
	}

	/*********************************** BDD SUITES ***********************************/

	function run(){
		describe( "Breadcrumb Schema", function(){
			beforeEach( function( currentSpec ){
				model = getInstance( "BreadcrumbSchema@breadcrumb-buddy" );
			} );

			describe( "build", function(){

				it( "builds a BreadcrumbList for a normal trail", function(){
					var node = model.build(
						crumbs = [
							{ "name": "Home", "link": "http://localhost:60320/" },
							{ "name": "Blog", "link": "http://localhost:60320/posts/" },
							{ "name": "My Post", "link": "" }
						],
						requestRoot = variables.REQUEST_ROOT
					);

					expect( node[ "@type" ] ).toBe( "BreadcrumbList" );
					expect( node.itemListElement ).toHaveLength( 3 );

					var first = node.itemListElement[ 1 ];
					expect( first[ "@type" ] ).toBe( "ListItem" );
					expect( first.position ).toBe( 1 );
					expect( first.name ).toBe( "Home" );
					expect( first.item ).toBe( "http://localhost:60320/" );

					expect( node.itemListElement[ 2 ].item ).toBe( "http://localhost:60320/posts/" );
					expect( node.itemListElement[ 3 ].position ).toBe( 3 );
				} );

				it( "keeps its keys in a fixed order", function(){
					var node = model.build(
						crumbs = [ { "name": "Home", "link": "/" } ],
						baseUrl = variables.BASE_URL,
						pageUrl = "/"
					);

					expect( node.keyList() ).toBe( "@type,@id,itemListElement" );
					expect( node.itemListElement[ 1 ].keyList() ).toBe( "@type,position,name,item" );
				} );

				it( "has no @context of its own", function(){
					var node = model.build( crumbs = [ { "name": "Home", "link": "/" } ], baseUrl = variables.BASE_URL );

					expect( node.keyExists( "@context" ) ).toBeFalse();
				} );

				it( "leaves item out for a crumb with no link", function(){
					var node = model.build(
						crumbs = [
							{ "name": "Home", "link": "/" },
							{ "name": "Empty", "link": "" },
							{ "name": "Blank", "link": "   " },
							{ "name": "Missing" }
						],
						baseUrl = variables.BASE_URL
					);

					expect( node.itemListElement[ 1 ].keyExists( "item" ) ).toBeTrue();
					expect( node.itemListElement[ 2 ].keyExists( "item" ) ).toBeFalse();
					expect( node.itemListElement[ 3 ].keyExists( "item" ) ).toBeFalse();
					expect( node.itemListElement[ 4 ].keyExists( "item" ) ).toBeFalse();
				} );

				it( "skips a crumb with no name and numbers the rest from 1", function(){
					var node = model.build(
						crumbs = [
							{ "name": "", "link": "/" },
							{ "name": "Content", "link": "" },
							{ "name": "   ", "link": "/blank" },
							{ "link": "/nameless" },
							{ "name": "Pages", "link": "/pages" }
						],
						baseUrl = variables.BASE_URL
					);

					expect( node.itemListElement ).toHaveLength( 2 );
					expect( node.itemListElement[ 1 ].name ).toBe( "Content" );
					expect( node.itemListElement[ 1 ].position ).toBe( 1 );
					expect( node.itemListElement[ 2 ].name ).toBe( "Pages" );
					expect( node.itemListElement[ 2 ].position ).toBe( 2 );
				} );

				it( "returns an empty struct when no crumb has a name", function(){
					expect( model.build( crumbs = [] ) ).toBeEmpty();
					expect( model.build( crumbs = [ { "name": "", "link": "/" } ] ) ).toBeEmpty();
				} );

				it( "does not HTML-encode a name", function(){
					var node = model.build( crumbs = [ { "name": "R&D <Team>", "link": "" } ] );

					expect( node.itemListElement[ 1 ].name ).toBe( "R&D <Team>" );
				} );

				it( "ignores a crumb that is not a usable struct", function(){
					var node = model.build(
						crumbs = [ "not a struct", { "name": [ "nope" ], "link": "/x" }, { "name": "Good", "link": { "a": 1 } } ],
						baseUrl = variables.BASE_URL
					);

					expect( node.itemListElement ).toHaveLength( 1 );
					expect( node.itemListElement[ 1 ].name ).toBe( "Good" );
					expect( node.itemListElement[ 1 ].keyExists( "item" ) ).toBeFalse();
				} );

			} );

			describe( "links", function(){

				it( "rebuilds a link on this site on the base address", function(){
					expect( itemFor( "http://localhost:60320/posts/12" ).item ).toBe( "https://example.com/posts/12" );
					expect( itemFor( "HTTP://LOCALHOST:60320/posts/12" ).item ).toBe( "https://example.com/posts/12" );
					expect( itemFor( "http://localhost:60320/" ).item ).toBe( "https://example.com/" );
					expect( itemFor( "http://localhost:60320" ).item ).toBe( "https://example.com/" );
					expect( itemFor( "http://localhost:60320?page=2" ).item ).toBe( "https://example.com/?page=2" );
				} );

				it( "accepts a base address with a trailing slash", function(){
					expect( itemFor( link = "/posts", baseUrl = "https://example.com/" ).item ).toBe( "https://example.com/posts" );
				} );

				it( "leaves a link to another site alone", function(){
					expect( itemFor( "https://other.example.org/page" ).item ).toBe( "https://other.example.org/page" );
					expect( itemFor( "//cdn.example.org/page" ).item ).toBe( "//cdn.example.org/page" );
				} );

				it( "does not mistake a host that only starts with this site's host", function(){
					expect( itemFor( "http://localhost:60320.evil.example/x" ).item ).toBe( "http://localhost:60320.evil.example/x" );
					expect( itemFor( "http://localhost:603201/x" ).item ).toBe( "http://localhost:603201/x" );
				} );

				it( "leaves a link on this site alone when there is no base address", function(){
					expect( itemFor( link = "http://localhost:60320/posts", baseUrl = "" ).item ).toBe( "http://localhost:60320/posts" );
				} );

				it( "puts a path on the base address", function(){
					expect( itemFor( "/posts" ).item ).toBe( "https://example.com/posts" );
					expect( itemFor( "posts" ).item ).toBe( "https://example.com/posts" );
					expect( itemFor( "./posts" ).item ).toBe( "https://example.com/posts" );
				} );

				it( "puts a path on the request's origin when there is no base address", function(){
					expect( itemFor( link = "/posts", baseUrl = "" ).item ).toBe( "http://localhost:60320/posts" );
				} );

				it( "leaves item out when a path has nothing to stand on", function(){
					// an app can build its links with no origin at all
					var item = itemFor( link = "/posts", baseUrl = "", requestRoot = "/" );

					expect( item.keyExists( "item" ) ).toBeFalse();
				} );

				it( "leaves item out for a link that is not a web address", function(){
					for ( var link in [ "mailto:someone@example.com", "javascript:alert(1)", "tel:+15555550100", "##top", "?page=2" ] ) {
						expect( itemFor( link ).keyExists( "item" ) ).toBeFalse( "[#link#] should give no item" );
					}
				} );

			} );

			describe( "isSafeLink", function(){

				it( "accepts a path, a fragment and a web address", function(){
					for ( var link in [ "/posts", "posts", "./posts", "posts/12:30", "/a?time=12:30", "index.cfm?event=mymodule:pages.index", "##top", "?page=2", "//cdn.example.org/x", "http://example.com/", "HTTPS://example.com/" ] ) {
						expect( model.isSafeLink( link ) ).toBeTrue( "[#link#] should be safe" );
					}
				} );

				it( "rejects an empty link and any other scheme", function(){
					var links = [
						"",
						"   ",
						"javascript:alert(1)",
						"JavaScript:alert(1)",
						"  javascript:alert(1)",
						"java" & chr( 9 ) & "script:alert(1)",
						"java" & chr( 10 ) & "script:alert(1)",
						chr( 1 ) & "javascript:alert(1)",
						"data:text/html,<script>alert(1)</script>",
						"vbscript:msgbox(1)",
						"mailto:someone@example.com",
						"tel:+15555550100",
						// a raw event name is not a link: pass event.buildLink() to push()
						"mymodule:pages.index"
					];

					for ( var link in links ) {
						expect( model.isSafeLink( link ) ).toBeFalse( "[#link#] should not be safe" );
					}
				} );

			} );

			describe( "@id", function(){

				it( "follows the page address", function(){
					var node = model.build(
						crumbs = [ { "name": "Home", "link": "/" } ],
						baseUrl = variables.BASE_URL,
						pageUrl = "https://example.com/posts/12"
					);

					expect( node[ "@id" ] ).toBe( "https://example.com/posts/12##breadcrumb" );
				} );

				it( "makes a page path absolute", function(){
					var node = model.build(
						crumbs = [ { "name": "Home", "link": "/" } ],
						baseUrl = variables.BASE_URL,
						pageUrl = "/posts/12"
					);

					expect( node[ "@id" ] ).toBe( "https://example.com/posts/12##breadcrumb" );
				} );

				it( "is absent without a page address, whatever the last crumb links to", function(){
					var node = model.build(
						crumbs = [ { "name": "Home", "link": "/" }, { "name": "Post", "link": "/posts/12" } ],
						baseUrl = variables.BASE_URL
					);

					expect( node.keyExists( "@id" ) ).toBeFalse();
				} );

			} );

			describe( "toScriptTag", function(){

				it( "returns an empty string for an empty node", function(){
					expect( model.toScriptTag( model.build( crumbs = [] ) ) ).toBe( "" );
				} );

				it( "wraps the node in a JSON-LD script tag with @context first", function(){
					var tag = model.toScriptTag(
						model.build( crumbs = [ { "name": "Home", "link": "/" } ], baseUrl = variables.BASE_URL )
					);

					expect( left( tag, len( variables.TAG_OPEN ) ) ).toBe( variables.TAG_OPEN );
					expect( right( tag, len( variables.TAG_CLOSE ) ) ).toBe( variables.TAG_CLOSE );
					expect( left( jsonOf( tag ), 11 ) ).toBe( '{"@context"' );

					var data = deserializeJSON( jsonOf( tag ) );
					expect( data[ "@context" ] ).toBe( "https://schema.org" );
					expect( data[ "@type" ] ).toBe( "BreadcrumbList" );
					expect( data.itemListElement[ 1 ].item ).toBe( "https://example.com/" );
				} );

				it( "writes positions as whole numbers", function(){
					var tag = model.toScriptTag(
						model.build( crumbs = [ { "name": "One", "link": "" }, { "name": "Two", "link": "" } ] )
					);

					expect( tag ).toInclude( '"position":1,' );
					expect( tag ).toInclude( '"position":2,' );
					expect( tag ).notToInclude( "1.0" );
				} );

				it( "survives a name with an ampersand, a quote and a closing script tag", function(){
					var name = 'R&D "Team" </script><script>alert(1)</script>';
					var tag = model.toScriptTag( model.build( crumbs = [ { "name": name, "link": "" } ] ) );
					var json = jsonOf( tag );

					// the only "<" left in the whole tag are the two that belong to the tag itself
					expect( json ).notToInclude( "<" );
					expect( isJSON( json ) ).toBeTrue();
					expect( deserializeJSON( json ).itemListElement[ 1 ].name ).toBe( name );
				} );

				it( "keeps a name that looks like a number or a boolean as text", function(){
					for ( var name in [ "2024", "1.0", "true", "yes", "007" ] ) {
						var tag = model.toScriptTag( model.build( crumbs = [ { "name": name, "link": "" } ] ) );

						expect( tag ).toInclude( '"name":"#name#"', "[#name#] should be written as a JSON string" );
					}
				} );

			} );

		} );
	}

}
