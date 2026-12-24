component {

	function configure(){

		// A helper closure shared by two rules below. The pause keeps requests inside it
		// together. `text` must stay unscoped: on Adobe ColdFusion `arguments.text` reads the
		// right value even when calls overlap, so it would hide what the spec looks for.
		var slowEcho = function( text ) {
			sleep( 50 );
			return text;
		};

		return {
            // Override view if desired
            "view" = "breadcrumbs/index",
            // Override view module if desired
            "viewModule" = "breadcrumb-buddy",
            // if no matching rule found, default to this event
            "defaultEvent" = "main.index",
            // log rule errors and keep rendering (true rethrows after logging)
            "throwOnError" = false,
            // Event-Based breadcrumb rules
            "events" = {
                // Home
                "main.index" = function( trail, event, rc, prc ) {
                    trail.push( "Home", event.buildLink( "" ) );
                },

                // Categories
                "categories.index" = function( trail, event, rc, prc ) {
                    trail.parent( "home" )
                        .push( "Categories", event.buildLink( "categories." ) );
                },
                "categories.show" = function( trail, event, rc, prc ) {
                    trail.parent( "categories.index" )
                        .push( prc.category.name, event.buildLink( "categories.#prc.category.id#." ) );
                },

                // Products
                "products.index" = function( trail, event, rc, prc ) {
                    trail.parent( "home" )
                        .push( "Products", event.buildLink( "products." ) );
                },
                
                "products.show" = function( trail, event, rc, prc ) {

                    // if categories exist
                    if ( rc.keyExists( "categoriesPath" ) ) {
                        
                        trail.parent( "categories.index" );
                        
                        var categories = listToArray( rc.categoriesPath, "/" );
                        var parentSlugs = [ "categories" ];
                        
                        categories.each( function( categorySlug ) {
                            var category = prc.allCategories.filter( function( item ) {
                                return item.slug == categorySlug;
                            } );
                            if ( category.len() ) {
                                trail.push( category[ 1 ].name, event.buildLink( "#parentSlugs.toList( "/" )#/#category[ 1 ].slug#." ) );
                                parentSlugs.append( category[ 1 ].slug );
                            }
                        } );
                        
                    } else {
                        trail.parent( "products.index" );
                    }
                    
                    // finally add the current product
                    trail.push( prc.product.name, event.buildLink( "products.#prc.product.slug#." ) );
                },

                // Posts
                "posts.index" = function( trail, event, rc, prc ) {
                    trail.parent( "home" )
                        .push( "Blog", event.buildLink( "posts." ) );
                },
                "posts.show" = function( trail, event, rc, prc ) {
                    trail.parent( "posts.index" )
                        .push( prc.post.name, event.buildLink( "posts.#prc.post.id#." ) );         
                },

                // Pages
                "pages.show" = function( trail, event, rc, prc ) {
                    trail.parent( "home" );

                    var pageHierarchy = [];
                    var currentPage = prc.page;
                    var rootUrl = event.buildLink( "" );
                    var hasParents = len( currentPage.parent );
                
                    // Collect pages from current to root
                    pageHierarchy.append( currentPage );
                    while( hasParents ) {
                        var parent = prc.allPages.filter( function( page ) {
                            return page.id == currentPage.parent;
                        } );
                        if( parent.len() ) {
                            parent = parent[ 1 ];
                            pageHierarchy.append( parent );
                            currentPage = parent;
                            hasParents = len( parent.parent );
                        } else {
                            hasParents = false;
                        }
                    }
                
                    // Build breadcrumb trail in correct order (root to current)
                    var urlBuilder = rootUrl;
                    for ( var i = pageHierarchy.len(); i > 0; i-- ) {
                        var page = pageHierarchy[ i ];
                        urlBuilder &= page.slug & "/";
                        trail.push( page.name, urlBuilder );
                    }
                },

                // Errors
                "errors.onMissingPage" = function( trail, event, rc, prc ) {
                    trail.parent( "home" );
                },

                // ------------------------------------------------------------------
                // Test fixtures below: exercise matching semantics and error handling
                // ------------------------------------------------------------------

                // Regex rule (anchored at match time): matches legal.privacy, legal.terms, etc.
                "legal\..*" = function( trail, event, rc, prc ) {
                    trail.parent( "home" )
                        .push( "Legal", event.buildLink( "legal" ) );
                },

                // Regex rule proving EXACT keys beat regex: products.show/products.index
                // above must win over this pattern.
                "products\..*" = function( trail, event, rc, prc ) {
                    trail.parent( "home" )
                        .push( "Products (regex)", event.buildLink( "products" ) );
                },

                // Same pattern as the testmodule contribution: the app config must win.
                "testmodule:reports\..*" = function( trail, event, rc, prc ) {
                    trail.parent( "home" )
                        .push( "Global Reports", event.buildLink( "testmodule/reports" ) );
                },

                // A label that is not a page, in the middle of a trail, then the current
                // page. Neither is given a link, so neither may come out with one.
                "sections.page" = function( trail, event, rc, prc ) {
                    trail.parent( "home" )
                        .push( "Section" )
                        .push( "Current Page", "" );
                },

                // Rule that always fails: exercises logging + throwOnError behavior
                "boom.index" = function( trail, event, rc, prc ) {
                    throw( type = "Boom", message = "This breadcrumb rule always fails" );
                },

                // Mutually recursive rules: exercise the circular parent guard
                "cycles.a" = function( trail, event, rc, prc ) {
                    trail.parent( "cycles.b" )
                        .push( "Cycle A" );
                },
                "cycles.b" = function( trail, event, rc, prc ) {
                    trail.parent( "cycles.a" )
                        .push( "Cycle B" );
                },

                // A diamond: two branches that both climb to home. This is legal, but it
                // used to be reported as a loop because every branch shared one visited
                // list, so the second branch found main.index already in it.
                "diamond.leaf" = function( trail, event, rc, prc ) {
                    trail.parent( "diamond.left" )
                        .parent( "diamond.right" )
                        .push( "Leaf" );
                },
                "diamond.left" = function( trail, event, rc, prc ) {
                    trail.parent( "home" )
                        .push( "Left" );
                },
                "diamond.right" = function( trail, event, rc, prc ) {
                    trail.parent( "home" )
                        .push( "Right" );
                },

                // Requested at the same moment by ConcurrentRequests.cfc. Two rules that call
                // one helper closure: each request must get its own name back.
                "probes.first" = function( trail, event, rc, prc ) {
                    trail.push( slowEcho( prc.name ) );
                },
                "probes.second" = function( trail, event, rc, prc ) {
                    trail.push( slowEcho( prc.name ) );
                },
                // Two rules that climb towards each other. The pause lets both requests start
                // before either asks for its parent.
                "probes.up" = function( trail, event, rc, prc ) {
                    sleep( 250 );
                    trail.parent( "probes.down" ).push( "Up" );
                },
                "probes.down" = function( trail, event, rc, prc ) {
                    sleep( 250 );
                    trail.parent( "probes.up" ).push( "Down" );
                }
            },
            "aliases": {
                "home" = "main.index"
            },
            // The app's per-module overrides. This is the only way one module's config can
            // affect another, and it always beats what the module asked for, key by key.
            "modules" = {
                // plainmodule contributed no view of its own; the app gives it one anyway,
                // pointing at an APP view (viewModule "" = this app, not a module)
                "plainmodule" = {
                    "view" = "breadcrumbs/hostoverride",
                    "viewModule" = ""
                },
                // badmodule asked for its own defaultEvent; the app takes it back
                "badmodule" = {
                    "defaultEvent" = "main.index"
                }
            }
        };
	}

}
