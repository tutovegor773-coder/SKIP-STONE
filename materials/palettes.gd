# Color design in sRGB. Amplitude and time frequencies match the stone simulation.
extends RefCounted

const PRESETS := [
	{ # Sunset lake
		"sun": Vector3(.149,.09,-1.), "sun_color":"ffbd74", "horizon":"ffccab", "sky":"0e305a",
		"deep":"082237", "shoal":"346677", "rock":"73665f","plants":"425225",
		"mist":.00069,"humidity":-.025,"snow":.308,"wave":.025,"rough":.77,"ambient":"a1b6da"
	},
	{ # Woodland river
		"sun":Vector3(-.2,.39,-1.), "sun_color":"ffe9b5", "horizon":"dff4e8", "sky":"508ac1",
		"deep":"10313b", "shoal":"364b3c", "rock":"655d51", "plants":"537627",
		"mist":.00154,"humidity":.018,"snow":.78,"wave":.038,"rough":1.19,"ambient":"d2dcd4"
	},
	{ # Coral bay
		"sun":Vector3(-.146,.202,-1.), "sun_color":"fff1d2", "horizon":"b7edfe", "sky":"1167b3",
		"deep":"006678","shoal":"408d81","rock":"ad9a81","plants":"417631",
		"mist":.00074,"humidity":-.044,"snow":.97,"wave":.05,"rough":1.36,"ambient":"ddffff"
	},
	{ # Alpine tarn
		"sun":Vector3(-.35,.38,-1.), "sun_color":"ffd8a9", "horizon":"eabcb3", "sky":"45659d",
		"deep":"0a3244","shoal":"26414d","rock":"6e7184","plants":"314346",
		"mist":.00062,"humidity":-.043,"snow":.119,"wave":.019,"rough":.55,"ambient":"aac6f2"
	},
	{ # Polar strait
		"sun":Vector3(.108,.193,-1.), "sun_color":"ffefd6", "horizon":"c0e0fc", "sky":"2b709d",
		"deep":"022139","shoal":"164761","rock":"54788a","plants":"e3f3ff",
		"mist":.00106,"humidity":.035,"snow":.021,"wave":.032,"rough":1.15,"ambient":"9bc8f5"
	},
	{ # Abandoned Lake
		"sun":Vector3(.086,.083,-1.), "sun_color":"ffd29c", "horizon":"ffc691", "sky":"29486d",
		"deep":"102c37","shoal":"437166","rock":"675f52","plants":"556423",
		"mist":.0022,"humidity":-.018,"snow":.41,"wave":.028,"rough":.68,"ambient":"b4cfe4"
	}
]

# The third option preserves the original light in the five classic biomes.
# Surface height is a physics parameter: only the small wind ripples change.
const LIGHT := [
	{"sun":Vector3(-.12,.122,-1.),"sun_color":"ffe1bd","horizon":"ffe7d9","sky":"6d8da9",
	 "ambient":"d3deec","mist":.0098,"humidity":.042,"power":.68,"beam":.3,"wind":.39,"fill":.82},
	{"sun":Vector3(.16,.38,-1.),"sun_color":"fff4db","horizon":"cbeaff","sky":"165fa7",
	 "ambient":"c9e6ff","mist":.00098,"humidity":-.046,"power":1.95,"beam":.91,"wind":.91,"fill":.72},
	{"power":1.88,"beam":1.0,"wind":.75,"fill":.67},
	{"sun":Vector3(-.15,.22,-1.),"sun_color":"dbe8f9","horizon":"bacad6","sky":"465e79",
	 "ambient":"b6c8dd","mist":.0043,"humidity":.15,"power":.52,"beam":.04,"wind":1.45,"fill":.91},
	{"sun":Vector3(.071,.018,-1.),"sun_color":"a6b0fc","horizon":"7694c4","sky":"0c1948",
	 "ambient":"86a6df","mist":.0018,"humidity":.011,"power":.37,"beam":.19,"wind":.5,"fill":.48}
]

static func for_scene(index:int, weather:int) -> Dictionary:
	var palette:Dictionary = PRESETS[index].duplicate()
	palette.merge(LIGHT[weather],true)
	if weather==4:
		palette.deep = Color(palette.deep).darkened(.39).to_html(false)
		palette.shoal = Color(palette.shoal).darkened(.21).to_html(false)
	if index==1:
		palette.wind *= 1.17
	return palette
