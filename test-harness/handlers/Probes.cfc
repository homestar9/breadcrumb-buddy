/**
 * Lets a spec ask for a trail over HTTP and get its crumbs back as JSON.
 * See tests/specs/integration/ConcurrentRequests.cfc.
 */
component extends="BaseHandler" {

	/**
	 * Returns the crumbs of the fixture rule `probes.{rule}`, with the caller's name in prc
	 * the way a real handler puts its record there.
	 */
	function show( event, rc, prc ) {
		param rc.name = "";
		prc.name = rc.name;

		event.renderData(
			type = "json",
			data = breadcrumbs().generate( "probes.#rc.rule#" )
		);
	}

}
