component
    singleton
    hint="I turn a breadcrumb trail into schema.org BreadcrumbList data. I never touch the request: everything I need is passed in."
{

    /**
     * init
     * Constructor
     */
    function init() {
        return this;
    }

    /**
     * build
     * Builds a schema.org BreadcrumbList node from an array of { name, link } crumbs.
     *
     * - A crumb with no name is skipped (an icon-only Home crumb), and the rest are numbered from 1.
     * - A crumb with no link gets no `item`. Search engines read that as the page itself.
     * - Every `item` is an absolute address (see absoluteUrl()).
     * - The node has no `@context`, so it can go straight into a site's own `@graph`.
     * - No named crumbs gives an EMPTY struct. A BreadcrumbList with an empty
     *   itemListElement is Google's "Missing field itemListElement" error.
     *
     * @crumbs (array) The trail: { name, link } structs in order
     * @baseUrl (string) The site's public origin, e.g. "https://example.com". Links on this site are rebuilt on it
     * @pageUrl (string) The page's own address, used for `@id`. Never guessed from the last crumb
     * @requestRoot (string) The app root as this request builds it (event.buildLink( "" )). Tells which links are on this site
     */
    struct function build(
        required array crumbs,
        string baseUrl = "",
        string pageUrl = "",
        string requestRoot = ""
    ) {
        var base = reReplace( trim( arguments.baseUrl ), "/+$", "" );
        var origin = originOf( arguments.requestRoot );
        var items = [];
        var position = 0;

        for ( var crumb in arguments.crumbs ) {
            var name = textOf( crumb, "name" );
            if ( !len( trim( name ) ) ) {
                continue;
            }
            position++;

            var listItem = structNew( "ordered" );
            listItem[ "@type" ] = "ListItem";
            // javacast keeps the position serializing as 1, not 1.0, on Adobe CF
            listItem[ "position" ] = javacast( "int", position );
            listItem[ "name" ] = name;

            var target = absoluteUrl( textOf( crumb, "link" ), base, origin );
            if ( len( target ) ) {
                listItem[ "item" ] = target;
            }

            items.append( listItem );
        }

        var node = structNew( "ordered" );
        if ( !items.len() ) {
            return node;
        }

        node[ "@type" ] = "BreadcrumbList";
        var page = absoluteUrl( arguments.pageUrl, base, origin );
        if ( len( page ) ) {
            node[ "@id" ] = page & "##breadcrumb";
        }
        node[ "itemListElement" ] = items;

        return node;
    }

    /**
     * toScriptTag
     * Wraps a node from build() in a JSON-LD script tag, with `@context` as the first key.
     * An empty node gives an empty string, so nothing is printed for an empty trail.
     *
     * Every "<" in the JSON is written as its JSON escape (backslash u003c), so a name holding
     * "</script>" cannot close the tag. Nothing else needs escaping: the browser never
     * runs an ld+json block as script.
     *
     * @node (struct) A BreadcrumbList node from build()
     */
    string function toScriptTag( required struct node ) {
        if ( arguments.node.isEmpty() ) {
            return "";
        }

        var document = structNew( "ordered" );
        document[ "@context" ] = "https://schema.org";
        for ( var key in arguments.node ) {
            document[ key ] = arguments.node[ key ];
        }

        var json = replace( serializeJSON( document ), "<", chr( 92 ) & "u003c", "all" );

        return '<script type="application/ld+json">' & json & '</script>';
    }

    /**
     * absoluteUrl
     * Turns one link into the absolute address structured data needs, or "" when there is
     * no address worth naming.
     *
     * - "" stays "".
     * - A full http(s) address on this site (it starts with the request's origin) is rebuilt
     *   on `base`, so the data names one address whichever host served the request. With no
     *   `base` it is left alone.
     * - A full http(s) address on another site, and a protocol-relative "//host" one, are left alone.
     * - A link that is not safe to follow (isSafeLink()), a bare "#fragment" and a bare "?query" give "".
     * - A path ("/x", "x", "./x") is rooted and put on `base`, or else on the request's
     *   origin. With neither known it gives "": a relative address is never returned.
     *
     * @url (string) The link to convert
     * @base (string) The site's public origin with no trailing slash, or ""
     * @origin (string) The request's origin (originOf()), or ""
     */
    private string function absoluteUrl( required string url, required string base, required string origin ) {
        var value = trim( arguments.url );

        if ( !isSafeLink( value ) ) {
            return "";
        }

        if ( reFindNoCase( "^https?://", value ) ) {
            if ( !len( arguments.base ) || !isOnOrigin( value, arguments.origin ) ) {
                return value;
            }
            var rest = mid( value, len( arguments.origin ) + 1, len( value ) );
            return arguments.base & ( left( rest, 1 ) == "/" ? rest : "/" & rest );
        }

        if ( left( value, 2 ) == "//" ) {
            return value;
        }

        // a bare fragment or query is not a page, and neither is "http:" with no host
        if ( reFind( "^([##?]|[^/?##]*:)", value ) ) {
            return "";
        }

        var root = len( arguments.base ) ? arguments.base : arguments.origin;
        if ( !len( root ) ) {
            return "";
        }

        return root & "/" & reReplace( value, "^\.?/", "" );
    }

    /**
     * isSafeLink
     * Whether a link is safe to print as a link: it is not empty, and it has no scheme
     * other than http or https. So a path, a "//host" address, a "#fragment" and a full
     * http(s) address are safe, and "javascript:", "data:", "mailto:" and "tel:" are not.
     *
     * This is an allow-list on purpose. Encoding a link for an attribute does not stop
     * "javascript:alert(1)", which is a legal attribute value and runs on a click.
     *
     * Whitespace and control characters are dropped before the test, because a browser
     * drops them too: "java<tab>script:" runs as "javascript:". A colon before the first
     * "/", "?" or "#" marks a scheme.
     *
     * @link (string) The link to test
     */
    boolean function isSafeLink( required string link ) {
        var value = reReplace( arguments.link, "[[:cntrl:][:space:]]", "", "all" );

        if ( !len( value ) ) {
            return false;
        }
        if ( !reFind( "^[^/?##]*:", value ) ) {
            return true;
        }
        return reFindNoCase( "^https?:", value ) > 0;
    }

    /**
     * isOnOrigin
     * Whether a full address belongs to an origin. The origin must be followed by the end
     * of the address or by "/", "?" or "#", so "http://example.com.evil.com" is not on
     * "http://example.com". Compared without case. An empty origin matches nothing.
     *
     * @url (string) A full http(s) address
     * @origin (string) An origin from originOf(), or ""
     */
    private boolean function isOnOrigin( required string url, required string origin ) {
        var originLength = len( arguments.origin );

        if ( !originLength || compareNoCase( left( arguments.url, originLength ), arguments.origin ) != 0 ) {
            return false;
        }

        return len( arguments.url ) == originLength || listFind( "/,?,##", mid( arguments.url, originLength + 1, 1 ) ) > 0;
    }

    /**
     * originOf
     * The scheme and host (and port) of a full http(s) address: "http://localhost:60320/app/"
     * gives "http://localhost:60320". Anything else gives "": an app can build its links
     * with no origin at all, and then there is nothing to compare against.
     *
     * @url (string) The address to read the origin from
     */
    private string function originOf( required string url ) {
        var match = reMatchNoCase( "^https?://[^/?##]+", trim( arguments.url ) );
        return match.len() ? match[ 1 ] : "";
    }

    /**
     * textOf
     * Reads one key of a crumb as text. A crumb that is not a struct, a missing key and a
     * value that is not simple all give "", so a hand-built crumb can never break the output.
     *
     * @crumb (any) One crumb from the trail
     * @key (string) "name" or "link"
     */
    private string function textOf( required any crumb, required string key ) {
        if (
            !isStruct( arguments.crumb ) ||
            !arguments.crumb.keyExists( arguments.key ) ||
            !isSimpleValue( arguments.crumb[ arguments.key ] )
        ) {
            return "";
        }
        return toString( arguments.crumb[ arguments.key ] );
    }

}
