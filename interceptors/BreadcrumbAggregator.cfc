component hint="I invalidate the breadcrumb registry whenever modules load or unload so contributions stay in sync" {

    // DI (provider so the interceptor never races the module's model registration)
    property name="registry" inject="provider:BreadcrumbRegistry@breadcrumb-buddy";

    /**
     * configure
     * Nothing to configure; required by the interceptor contract.
     */
    function configure() {
    }

    /**
     * postModuleLoad
     * A module was loaded after startup (or later in the load sequence); its
     * breadcrumb contributions must be picked up on the next lookup.
     */
    function postModuleLoad( event, data ) {
        variables.registry.invalidate();
    }

    /**
     * postModuleUnload
     * A module was unloaded; its breadcrumb contributions must be dropped on
     * the next lookup.
     */
    function postModuleUnload( event, data ) {
        variables.registry.invalidate();
    }

}
