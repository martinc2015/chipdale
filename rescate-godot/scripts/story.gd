# The story of "Rescate en el Bosque": an original tale of two field mice and the Amber Acorn.
# Each panel: bg (scene to draw, or "game" to keep the frozen level behind), who (speaker), text.
extends RefCounted
class_name Story

const NAMES := {"nico": "NICO", "lila": "LILA", "baron": "BARÓN MAPACHE"}

const INTRO := [
	{"bg": "night", "who": "", "text": "Hace mucho tiempo, en lo alto del Bosque Alto, la Bellota de Ámbar daba luz y vida a cada raíz, a cada hoja y a cada criatura."},
	{"bg": "storm", "who": "", "text": "Pero una noche de tormenta, el Barón Mapache y sus nueve guardianes la arrancaron del Roble Mayor."},
	{"bg": "storm", "who": "baron", "text": "¡Con la Bellota de Ámbar en mis garras, todo el valle me pertenece! ¡Jo, jo, jo!"},
	{"bg": "storm", "who": "", "text": "Sin su luz, el bosque empezó a apagarse. Los animales huyeron... casi todos."},
	{"bg": "dawn", "who": "nico", "text": "Lila, no podemos quedarnos mirando cómo se apaga nuestro hogar."},
	{"bg": "dawn", "who": "lila", "text": "Entonces vamos, Nico. Diez territorios, nueve guardianes y un barón. Nada que dos ratones no puedan con unas cajas."},
	{"bg": "dawn", "who": "", "text": "Y así, al amanecer, comenzó el viaje de dos ratones contra todo un imperio."},
]

# chapter card for every level: title and a short dramatic line
const CHAPTERS := [
	["EL JARDÍN DE LOS GIGANTES", "Flores más altas que torres. Aquí empieza todo."],
	["CALLEJÓN SIN LUNA", "Las calles de la ciudad nunca duermen."],
	["EL TALLER DE HIERRO", "Engranajes que no perdonan a los distraídos."],
	["AZOTEAS DEL VIENTO", "Un paso en falso y la ciudad te traga."],
	["LAS CLOACAS", "Bajo la ciudad, algo se arrastra en la oscuridad."],
	["EL BOSQUE MARCHITO", "Así se ve el hogar sin la Bellota de Ámbar."],
	["LA MONTAÑA BLANCA", "El frío no tiene piedad de los pequeños."],
	["LA TORRE DEL RELOJ", "Cada segundo cuenta. El Barón lo sabe."],
	["EL LABORATORIO", "Aquí nacieron los peores inventos del Barón."],
	["LA FORTALEZA DEL BARÓN", "La Bellota de Ámbar está tan cerca que ya se siente su calor."],
]

# what each guardian says before the fight, and the hero who answers
const BOSS_TALK := [
	[["mole", "¿Quién anda pisando MI jardín? ¡Fuera de aquí, enanos!"], ["nico", "Venimos por la Bellota de Ámbar. Apartate, Topo."]],
	[["lizard", "Tic, tac, clic... ¡Me dieron cuerda para aplastarlos!"], ["lila", "Entonces veamos cuánto te dura la cuerda."]],
	[["robot", "OBJETIVO: DOS RATONES. ORDEN: ¡SALTAR ENCIMA!"], ["nico", "Error de cálculo, cacharro."]],
	[["crow", "Todo lo que brilla es mío... ¡y ustedes brillan de miedo!"], ["lila", "Lo único que te vas a llevar es una caja por la cabeza."]],
	[["rat", "Acá abajo mando yo. Nadie sale vivo de mis cloacas."], ["nico", "Nosotros sí. Pasando por arriba tuyo."]],
	[["owl", "El Barón me dio esta armadura para vigilar lo que queda del bosque."], ["lila", "¡Este bosque es nuestro hogar, no su jardín!"]],
	[["yeti", "¡GRRRAAAAH! ¡NADIE CRUZA LA MONTAÑA!"], ["nico", "...Bueno, eso quedó clarísimo."]],
	[["clock", "Su tiempo... se ha... terminado."], ["lila", "Tu reloj atrasa, chatarra."]],
	[["mad", "¡Ratones! ¡Justo lo que faltaba para mi gran experimento! ¡Ji, ji, ji!"], ["nico", "Nada de experimentos. Solo la Bellota."]],
	[["baron", "Así que ustedes son los ratoncitos que desarmaron mi imperio."], ["lila", "Devolvé la Bellota de Ámbar, Barón."], ["baron", "¡Vengan a buscarla, si se atreven!"]],
]

const ENDING := [
	{"bg": "throne", "who": "baron", "text": "¡Imposible! ¡Derrotado por dos... RATONES!"},
	{"bg": "throne", "who": "", "text": "La Bellota de Ámbar rodó a los pies de Nico y Lila, todavía tibia y brillante."},
	{"bg": "ending", "who": "", "text": "Esa misma noche la devolvieron al corazón del Roble Mayor. Su luz corrió por raíces, ramas y hojas."},
	{"bg": "ending", "who": "", "text": "El Bosque Alto despertó. Y los animales volvieron, uno por uno."},
	{"bg": "ending", "who": "nico", "text": "¿Y ahora qué hacemos, Lila?"},
	{"bg": "ending", "who": "lila", "text": "Ahora descansamos, Nico. Un rato. Hasta la próxima aventura."},
]

const BOSS_NAMES := {"mole": "TOPO GRUÑÓN", "lizard": "LAGARTIJA DE LATA", "robot": "ROBOT SALTARÍN", "crow": "CUERVO LADRÓN",
	"rat": "RATA DE TUBERÍA", "owl": "BÚHO BLINDADO", "yeti": "YETI DE NIEVE", "clock": "AUTÓMATA GUARDIÁN", "mad": "CIENTÍFICO LOCO", "baron": "BARÓN MAPACHE"}

static func speaker_name(who: String) -> String:
	if NAMES.has(who):
		return NAMES[who]
	return BOSS_NAMES.get(who, "")

# solo: only Nico is on the field, so he gives every answer
static func boss_panels(index: int, solo := false) -> Array:
	var out := []
	for line in BOSS_TALK[mini(index, BOSS_TALK.size() - 1)]:
		var who: String = "nico" if solo and line[0] == "lila" else line[0]
		out.append({"bg": "game", "who": who, "text": line[1]})
	return out

static func roman(n: int) -> String:
	return ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][clampi(n, 0, 9)]
