/**
 * Breadcrumb rules under simultaneous web requests (BCRUMB-5).
 *
 * A rule is one closure that every request calls, and Adobe ColdFusion lets one call read
 * another's arguments when two requests are inside the same closure together. The rules must
 * run in real requests: Adobe 2025 fixed the case where a cfthread calls the closure, so a
 * spec that calls a rule from a thread passes there with the bug still present. The threads
 * below only send the requests.
 */
component extends="tests.resources.BaseIntegrationSpec" appMapping="root" {

	/*********************************** LIFE CYCLE Methods ***********************************/

	function beforeAll(){
		super.beforeAll();
		// start the app under test, so the simultaneous requests do not queue behind its startup
		cfhttp( url = probeUrl( "first", "warmup" ), result = "local.warmup", timeout = 60 );
	}

	function afterAll(){
		super.afterAll();
	}

	/*********************************** BDD SUITES ***********************************/

	function run(){
		describe( "Breadcrumb rules under simultaneous requests", function(){

			it( "gives each request its own crumbs when rules share a helper closure", function() {
				for ( var round = 1; round <= 3; round++ ) {
					var probes = [];
					for ( var i = 1; i <= 6; i++ ) {
						probes.append( {
							"rule": i % 2 ? "first" : "second",
							"name": "round-#round#-request-#i#"
						} );
					}

					var trails = requestTogether( probes );

					for ( var i = 1; i <= probes.len(); i++ ) {
						expect( trails[ i ] ).toBe( [ probes[ i ].name ], "crumbs of #probes[ i ].name#" );
					}
				}
			} );

			it( "finishes both trails when two requests climb towards each other", function() {
				var trails = requestTogether( [
					{ "rule": "up", "name": "" },
					{ "rule": "down", "name": "" }
				] );

				expect( trails[ 1 ] ).toBe( [ "Down", "Up" ] );
				expect( trails[ 2 ] ).toBe( [ "Up", "Down" ] );
			} );

		} );
	}

	/*********************************** HELPERS ***********************************/

	/**
	 * The address of a fixture rule's trail on the server running this spec. The name must
	 * be URL-safe: Lucee encodes the address itself, so encoding it here would do it twice.
	 */
	private string function probeUrl( required string rule, required string name ) {
		return "http://#cgi.http_host#/probes/#arguments.rule#?name=#arguments.name#";
	}

	/**
	 * Requests every probe at the same moment and returns the crumb names of each, in the
	 * order given. Fails the spec when a request does not come back as a JSON trail.
	 *
	 * @probes (array) The trails to request: [ { rule, name } ]
	 */
	private array function requestTogether( required array probes ) {
		var threadNames = [];
		for ( var probe in arguments.probes ) {
			var threadName = "probe_#createUUID()#";
			threadNames.append( threadName );
			thread name=threadName action="run" address=probeUrl( probe.rule, probe.name ) {
				cfhttp( url = attributes.address, result = "thread.response", timeout = 30 );
			}
		}
		thread action="join" name=threadNames.toList() timeout=60000;

		// An expectation inside a thread never reaches TestBox, so check here.
		var trails = [];
		for ( var threadName in threadNames ) {
			var result = cfthread[ threadName ];
			expect( result.status ).toBe( "COMPLETED", result.keyExists( "error" ) ? result.error.message : "" );
			expect( result.response.statusCode ).toInclude( "200" );
			expect( isJSON( result.response.fileContent ) ).toBeTrue( "not JSON: #left( result.response.fileContent, 300 )#" );

			var names = [];
			for ( var crumb in deserializeJSON( result.response.fileContent ) ) {
				names.append( crumb.name );
			}
			trails.append( names );
		}
		return trails;
	}

}
