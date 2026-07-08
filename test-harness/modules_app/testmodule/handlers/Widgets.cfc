/**
 * Widgets handler for the breadcrumb contribution test module
 */
component {

	variables._widgets = [
		{ id: 1, name: "Flux Capacitor" },
		{ id: 2, name: "Sonic Screwdriver" }
	];

	/**
	 * List all widgets
	 */
	function index( event, rc, prc ){
		prc.widgets = variables._widgets;
	}

	/**
	 * Show a single widget
	 */
	function show( event, rc, prc ){
		param rc.id = 1;

		prc.widget = variables._widgets.filter( function( item ){
			return item.id == rc.id;
		} );

		if ( !prc.widget.len() ) {
			throw( "Not Found", "NotFound" );
		}

		prc.widget = prc.widget[ 1 ];
	}

}
