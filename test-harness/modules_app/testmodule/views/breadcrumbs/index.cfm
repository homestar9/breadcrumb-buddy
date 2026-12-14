<!---
    testmodule's OWN breadcrumb template. Proves a module can render its own screens in its
    own markup while the rest of the app keeps the app's. The marker class is what the specs
    assert on -- it appears nowhere else.
--->
<cfparam name="args.breadcrumbs" default="#[]#" />
<cfoutput>
    <nav aria-label="breadcrumb" class="testmodule-crumbs">
        <ol>
            <cfloop array="#args.breadcrumbs#" item="item">
                <li>#encodeForHtml( item.name )#</li>
            </cfloop>
        </ol>
    </nav>
</cfoutput>
