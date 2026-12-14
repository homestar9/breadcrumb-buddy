<!---
    The stock breadcrumb template. args.breadcrumbs is an array of { name, link } structs.

    - Names and links are encoded here, so a rule pushes plain text.
    - The last crumb is the current page and is never linked.
    - A crumb with an empty or missing link is printed as text, with no <a>. So is a crumb
      whose link is not safe to follow, such as "javascript:" (see isSafeLink()).
    - The link goes through encodeForHtml(), not encodeForHtmlAttribute(). BoxLang only has
      the second with the bx-esapi module, and this module has no dependencies. Inside a
      double-quoted attribute the first is enough: it encodes the quote and the ampersand.
--->
<cfparam name="args.breadcrumbs" default="#[]#" />
<cfoutput>
    <nav aria-label="breadcrumb">
        <ol class="breadcrumb">
            <cfloop array="#args.breadcrumbs#" item="item" index="index">
                <cfset hasLink = item.keyExists( "link" ) && isSimpleValue( item.link ) && breadcrumbs().isSafeLink( item.link ) />
                <cfif ( index == args.breadcrumbs.len() )>
                    <li class="breadcrumb-item active" aria-current="page">#encodeForHtml( item.name )#</li>
                <cfelseif hasLink>
                    <li class="breadcrumb-item"><a href="#encodeForHtml( trim( item.link ) )#">#encodeForHtml( item.name )#</a></li>
                <cfelse>
                    <li class="breadcrumb-item">#encodeForHtml( item.name )#</li>
                </cfif>
            </cfloop>
        </ol>
    </nav>
</cfoutput>
