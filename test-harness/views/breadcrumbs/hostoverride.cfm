<!---
    An APP-owned breadcrumb template. The app points plainmodule at this one via
    moduleSettings[ "breadcrumb-buddy" ].modules.plainmodule, which is how a host overrules a
    module it did not write. The marker class is what the specs assert on.
--->
<cfparam name="args.breadcrumbs" default="#[]#" />
<cfoutput>
    <nav aria-label="breadcrumb" class="host-override-crumbs">
        <ol>
            <cfloop array="#args.breadcrumbs#" item="item">
                <li>#encodeForHtml( item.name )#</li>
            </cfloop>
        </ol>
    </nav>
</cfoutput>
