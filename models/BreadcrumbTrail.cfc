component
    accessors="true"
    hint="I am a breadcrumb trail composed of a list of crumbs leading up to the curent event"
{

    property name="crumbs" type="array";
    property name="visited" type="struct" hint="This branch's own copy of the ancestors climbed so far; guards against circular parent() references";

    // DI
    property name="breadcrumbService" inject="BreadcrumbService@breadcrumb-buddy";

    /**
     * init
     * Constructor
     */
    function init() {
        variables.crumbs = [];
        variables.visited = {};
        return this;
    }

    /**
     * push
     * Appends a crumb onto the breadcrumb trail
     *
     * The link is stored exactly as given. An empty link means the crumb has no link (the
     * current page, or a label that is not a page), and that is the one test for it:
     * `len( crumb.link )`. Before 3.0 an empty link was replaced with the app's root
     * address, which made such a crumb look like a link to the home page.
     *
     * @name (string) The name of the crumb to add to the trail
     * @link (string) The link to the crumb. Leave it out for a crumb with no link
     */
    function push(
        required string name,
        string link = ""
    ) {
        variables.crumbs.append( {
            "name": arguments.name,
            "link": arguments.link
        } );
        return this;
    }

    /**
     * parent
     * Prepends a parent breadcrumb trail onto the current trail
     * The result will merge the parent trail with the current trail
     *
     * @parentEvent (string) The event name to generate breadcrumbs for.
     */
    function parent( required string parentEvent ) {
        var parentTrail = breadcrumbService.generate( arguments.parentEvent, variables.visited );
        // loop through the parent trail backwards and prepend each crumb
        for ( var i = parentTrail.len(); i >= 1; i-- ) {
            variables.crumbs.prepend( parentTrail[ i ] );
        }
        return this;
    }

}
