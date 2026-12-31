# Color design in sRGB. Amplitude and time frequencies match the stone simulation.
extends RefCounted

const PRESETS := [
	{ # Sunset lake
		"sun": Vector3(.149,.09,-1.), "sun_color":"ffb36b", "horizon":"ffbc95", "sky":"163c6a",
		"deep":"0c253e", "shoal":"202434", "rock":"585965","plants":"414824",
		"mist":.00053,"humidity":-.041,"snow":.308,"wave":.025,"rough":.77,"ambient":"a1b6da"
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
	}
]
