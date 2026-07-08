<cfoutput>
<h1>Widgets</h1>
<ul>
	<cfloop array="#prc.widgets#" index="widget">
		<li><a href="#event.buildLink( "testmodule/widgets/#widget.id#" )#">#widget.name#</a></li>
	</cfloop>
</ul>
</cfoutput>
