component
    accessors="true"
    hint="I am a breadcrumb trail composed of a list of crumbs leading up to the curent event"
{

    property name="crumbs" type="array";
    property name="visited" type="struct" hint="This branch's own copy of the ancestors climbed so far; guards against circular parent() references";

    // DI
    property name="breadcrumbService" inject="BreadcrumbService@breadcrumb-buddy";
    property name="requestService" inject="coldbox:RequestService";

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
     * @name (string) The name of the crumb to add to the trail
     * @link (string) The link to the crumb. If not provided, it will default to the root of the app
     */
    function push(
        required string name,
        string link = ""
    ) {

        // otherwise just push the crumb onto the trail
        variables.crumbs.append( {
            "name": name,
            "link": len( link ) ? link : requestService.getContext().buildLink( "" )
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
