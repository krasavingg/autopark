extends RefCounted
const roster = [
	{
		"id": "t55",
		"name": "Т-55",
		"nation": "ru",
		"role": "main",
		"cost": 1,
		"hp": 250,
		"damage": 42,
		"reload": 1.18,
		"range": 2.1,
		"armor": 0.1,
		"spirit": "spirit"
	},
	{
		"id": "bmp1",
		"name": "БМП-1",
		"nation": "ru",
		"role": "recon",
		"cost": 1,
		"hp": 180,
		"damage": 28,
		"reload": 0.76,
		"range": 1.9,
		"armor": 0.04,
		"spirit": null
	},
	{
		"id": "isu",
		"name": "ИСУ-152",
		"nation": "ru",
		"role": "artillery",
		"cost": 2,
		"hp": 235,
		"damage": 67,
		"reload": 1.75,
		"range": 3.8,
		"armor": 0.07,
		"spirit": null
	},
	{
		"id": "t72",
		"name": "Т-72",
		"nation": "ru",
		"role": "heavy",
		"cost": 3,
		"hp": 530,
		"damage": 66,
		"reload": 1.47,
		"range": 1.8,
		"armor": 0.2,
		"spirit": "spirit"
	},
	{
		"id": "brem",
		"name": "БРЭМ-1",
		"nation": "ru",
		"role": "support",
		"cost": 4,
		"hp": 320,
		"damage": 31,
		"reload": 1.25,
		"range": 2.2,
		"armor": 0.09,
		"spirit": null
	},
	{
		"id": "t90",
		"name": "Т-90",
		"nation": "ru",
		"role": "main",
		"cost": 5,
		"hp": 650,
		"damage": 115,
		"reload": 1.17,
		"range": 2.45,
		"armor": 0.19,
		"spirit": null
	},
	{
		"id": "m48",
		"name": "M48",
		"nation": "us",
		"role": "main",
		"cost": 1,
		"hp": 245,
		"damage": 42,
		"reload": 1.16,
		"range": 2.1,
		"armor": 0.08,
		"spirit": "spirit"
	},
	{
		"id": "m113",
		"name": "M113",
		"nation": "us",
		"role": "support",
		"cost": 1,
		"hp": 185,
		"damage": 20,
		"reload": 1.12,
		"range": 2,
		"armor": 0.03,
		"spirit": null
	},
	{
		"id": "m109",
		"name": "M109",
		"nation": "us",
		"role": "artillery",
		"cost": 2,
		"hp": 214,
		"damage": 71,
		"reload": 1.82,
		"range": 3.9,
		"armor": 0.04,
		"spirit": null
	},
	{
		"id": "m60",
		"name": "M60",
		"nation": "us",
		"role": "heavy",
		"cost": 3,
		"hp": 475,
		"damage": 67,
		"reload": 1.44,
		"range": 1.9,
		"armor": 0.19,
		"spirit": null
	},
	{
		"id": "bradley",
		"name": "Bradley",
		"nation": "us",
		"role": "recon",
		"cost": 4,
		"hp": 360,
		"damage": 61,
		"reload": 0.85,
		"range": 2.5,
		"armor": 0.11,
		"spirit": "spirit"
	},
	{
		"id": "abrams",
		"name": "Abrams",
		"nation": "us",
		"role": "heavy",
		"cost": 5,
		"hp": 790,
		"damage": 104,
		"reload": 1.38,
		"range": 2.25,
		"armor": 0.27,
		"spirit": null
	},
	{
		"id": "type59",
		"name": "Type 59",
		"nation": "cn",
		"role": "heavy",
		"cost": 1,
		"hp": 300,
		"damage": 35,
		"reload": 1.35,
		"range": 1.75,
		"armor": 0.15,
		"spirit": null
	},
	{
		"id": "type63",
		"name": "Type 63",
		"nation": "cn",
		"role": "recon",
		"cost": 1,
		"hp": 170,
		"damage": 31,
		"reload": 0.81,
		"range": 2.1,
		"armor": 0.03,
		"spirit": "spirit"
	},
	{
		"id": "plz",
		"name": "PLZ-89",
		"nation": "cn",
		"role": "artillery",
		"cost": 2,
		"hp": 200,
		"damage": 70,
		"reload": 1.65,
		"range": 3.65,
		"armor": 0.05,
		"spirit": null
	},
	{
		"id": "type96",
		"name": "Type 96",
		"nation": "cn",
		"role": "main",
		"cost": 3,
		"hp": 440,
		"damage": 79,
		"reload": 1.24,
		"range": 2.3,
		"armor": 0.12,
		"spirit": "spirit"
	},
	{
		"id": "wz",
		"name": "WZ-653",
		"nation": "cn",
		"role": "support",
		"cost": 4,
		"hp": 385,
		"damage": 38,
		"reload": 1.2,
		"range": 2.35,
		"armor": 0.13,
		"spirit": null
	},
	{
		"id": "type99",
		"name": "Type 99",
		"nation": "cn",
		"role": "main",
		"cost": 5,
		"hp": 620,
		"damage": 106,
		"reload": 1.15,
		"range": 2.4,
		"armor": 0.16,
		"spirit": null
	},
	{
		"id": "leo1",
		"name": "Leopard 1",
		"nation": "de",
		"role": "main",
		"cost": 1,
		"hp": 250,
		"damage": 42,
		"reload": 1.18,
		"range": 2.1,
		"armor": 0.1,
		"spirit": "spirit"
	},
	{
		"id": "luchs",
		"name": "Luchs",
		"nation": "de",
		"role": "recon",
		"cost": 1,
		"hp": 180,
		"damage": 28,
		"reload": 0.76,
		"range": 1.9,
		"armor": 0.04,
		"spirit": null
	},
	{
		"id": "pzh",
		"name": "PzH 2000",
		"nation": "de",
		"role": "artillery",
		"cost": 2,
		"hp": 235,
		"damage": 67,
		"reload": 1.75,
		"range": 3.8,
		"armor": 0.07,
		"spirit": null
	},
	{
		"id": "leo4",
		"name": "Leopard 2A4",
		"nation": "de",
		"role": "heavy",
		"cost": 3,
		"hp": 530,
		"damage": 66,
		"reload": 1.47,
		"range": 1.8,
		"armor": 0.2,
		"spirit": "spirit"
	},
	{
		"id": "berge",
		"name": "Bergepanzer 3",
		"nation": "de",
		"role": "support",
		"cost": 4,
		"hp": 320,
		"damage": 31,
		"reload": 1.25,
		"range": 2.2,
		"armor": 0.09,
		"spirit": null
	},
	{
		"id": "leo7",
		"name": "Leopard 2A7",
		"nation": "de",
		"role": "main",
		"cost": 5,
		"hp": 650,
		"damage": 115,
		"reload": 1.17,
		"range": 2.45,
		"armor": 0.19,
		"spirit": null
	},
	{
		"id": "cent",
		"name": "Centurion",
		"nation": "gb",
		"role": "main",
		"cost": 1,
		"hp": 245,
		"damage": 42,
		"reload": 1.16,
		"range": 2.1,
		"armor": 0.08,
		"spirit": "spirit"
	},
	{
		"id": "fv",
		"name": "FV432",
		"nation": "gb",
		"role": "support",
		"cost": 1,
		"hp": 185,
		"damage": 20,
		"reload": 1.12,
		"range": 2,
		"armor": 0.03,
		"spirit": null
	},
	{
		"id": "as90",
		"name": "AS-90",
		"nation": "gb",
		"role": "artillery",
		"cost": 2,
		"hp": 214,
		"damage": 71,
		"reload": 1.82,
		"range": 3.9,
		"armor": 0.04,
		"spirit": null
	},
	{
		"id": "chief",
		"name": "Chieftain",
		"nation": "gb",
		"role": "heavy",
		"cost": 3,
		"hp": 475,
		"damage": 67,
		"reload": 1.44,
		"range": 1.9,
		"armor": 0.19,
		"spirit": null
	},
	{
		"id": "warrior",
		"name": "Warrior",
		"nation": "gb",
		"role": "recon",
		"cost": 4,
		"hp": 360,
		"damage": 61,
		"reload": 0.85,
		"range": 2.5,
		"armor": 0.11,
		"spirit": "spirit"
	},
	{
		"id": "chall",
		"name": "Challenger 2",
		"nation": "gb",
		"role": "heavy",
		"cost": 5,
		"hp": 790,
		"damage": 104,
		"reload": 1.38,
		"range": 2.25,
		"armor": 0.27,
		"spirit": null
	},
	{
		"id": "amx50",
		"name": "AMX-50",
		"nation": "fr",
		"role": "heavy",
		"cost": 1,
		"hp": 300,
		"damage": 35,
		"reload": 1.35,
		"range": 1.75,
		"armor": 0.15,
		"spirit": null
	},
	{
		"id": "amx10",
		"name": "AMX-10 RC",
		"nation": "fr",
		"role": "recon",
		"cost": 1,
		"hp": 170,
		"damage": 31,
		"reload": 0.81,
		"range": 2.1,
		"armor": 0.03,
		"spirit": "spirit"
	},
	{
		"id": "caesar",
		"name": "CAESAR",
		"nation": "fr",
		"role": "artillery",
		"cost": 2,
		"hp": 200,
		"damage": 70,
		"reload": 1.65,
		"range": 3.65,
		"armor": 0.05,
		"spirit": null
	},
	{
		"id": "amx30",
		"name": "AMX-30",
		"nation": "fr",
		"role": "main",
		"cost": 3,
		"hp": 440,
		"damage": 79,
		"reload": 1.24,
		"range": 2.3,
		"armor": 0.12,
		"spirit": "spirit"
	},
	{
		"id": "dcl",
		"name": "DCL",
		"nation": "fr",
		"role": "support",
		"cost": 4,
		"hp": 385,
		"damage": 38,
		"reload": 1.2,
		"range": 2.35,
		"armor": 0.13,
		"spirit": null
	},
	{
		"id": "leclerc",
		"name": "Leclerc",
		"nation": "fr",
		"role": "main",
		"cost": 5,
		"hp": 620,
		"damage": 106,
		"reload": 1.15,
		"range": 2.4,
		"armor": 0.16,
		"spirit": null
	}
]
const NATIONS = {
	"ru": {
		"name": "СССР / РФ",
		"short": "СССР/РФ",
		"icon": "Р",
		"text": "Прочность",
		"threshold": [
			2,
			4,
			6
		],
		"values": [
			0.16,
			0.29,
			0.5
		],
		"combined": 0.68
	},
	"us": {
		"name": "США",
		"short": "США",
		"icon": "С",
		"text": "Урон",
		"threshold": [
			2,
			4,
			6
		],
		"values": [
			0.14,
			0.3,
			0.47
		],
		"combined": 0.47
	},
	"cn": {
		"name": "Китай",
		"short": "КНР",
		"icon": "К",
		"text": "Скорострельность",
		"threshold": [
			2,
			4,
			6
		],
		"values": [
			0.17,
			0.32,
			0.55
		],
		"combined": 0.76
	},
	"de": {
		"name": "Германия",
		"short": "ФРГ",
		"icon": "Ф",
		"text": "Повторный удар",
		"threshold": [
			2,
			4,
			6
		],
		"values": [
			0.24,
			0.5,
			0.86
		],
		"combined": 1.05
	},
	"gb": {
		"name": "Великобритания",
		"short": "Брит.",
		"icon": "Б",
		"text": "Резерв при 50% HP",
		"threshold": [
			2,
			4,
			6
		],
		"values": [
			0.18,
			0.44,
			0.8
		],
		"combined": 0.8
	},
	"fr": {
		"name": "Франция",
		"short": "Фр.",
		"icon": "Ф",
		"text": "Урон рядом с союзником",
		"threshold": [
			2,
			4,
			6
		],
		"values": [
			0.16,
			0.31,
			0.52
		],
		"combined": 0.68
	}
}
const ROLES = {
	"heavy": {
		"name": "Броня",
		"icon": "Щ",
		"text": "Снижение урона",
		"threshold": [
			2,
			3
		],
		"values": [
			0.06,
			0.11
		]
	},
	"main": {
		"name": "Основной",
		"icon": "О",
		"text": "Урон",
		"threshold": [
			2,
			3
		],
		"values": [
			0.15,
			0.3
		]
	},
	"recon": {
		"name": "Разведка",
		"icon": "Р",
		"text": "Скорострельность",
		"threshold": [
			2,
			3
		],
		"values": [
			0.22,
			0.42
		]
	},
	"support": {
		"name": "Ремонт",
		"icon": "+",
		"text": "Лечение союзников",
		"threshold": [
			2,
			3
		],
		"values": [
			0.4,
			0.85
		]
	},
	"artillery": {
		"name": "САУ",
		"icon": "А",
		"text": "Урон по соседним целям",
		"threshold": [
			2,
			3
		],
		"values": [
			0.25,
			0.36
		]
	}
}
const ABILITIES = {
	"t55": {
		"name": "Точный выстрел",
		"desc": "Наносит 220% своего урона текущей цели.",
		"kind": "attack",
		"spirit": true
	},
	"bmp1": {
		"name": "Разведданные",
		"desc": "Наносит 80% урона и помечает цель: она получает на 25% больше урона в течение 4 с.",
		"kind": "attack"
	},
	"isu": {
		"name": "Фугасный залп",
		"desc": "160% урона цели и 55% соседним противникам в радиусе 1,4 клетки.",
		"kind": "attack"
	},
	"t72": {
		"name": "Динамическая защита",
		"desc": "Даёт себе щит на 30% максимальной прочности на 4 с.",
		"kind": "defense",
		"spirit": true
	},
	"brem": {
		"name": "Вызов ремонтника",
		"desc": "Призывает временную ремонтную машину на 7 с. Она лечит союзников и может быть уничтожена. Не более одной на БРЭМ.",
		"kind": "support"
	},
	"t90": {
		"name": "Ударная серия",
		"desc": "Выполняет два усиленных попадания по 110% урона; при гибели цели переключается на ближайшую в радиусе.",
		"kind": "attack"
	},
	"m48": {
		"name": "Бронебойный выстрел",
		"desc": "180% урона и снижение игровой брони цели на 10 п. п. на 4 с.",
		"kind": "attack",
		"spirit": true
	},
	"m113": {
		"name": "Полевая помощь",
		"desc": "Восстанавливает 30% максимальной прочности себе или наиболее раненому союзнику в радиусе 3,2 клетки.",
		"kind": "heal"
	},
	"m109": {
		"name": "Огневой шквал",
		"desc": "135% урона цели и 60% урона ближайшим противникам в радиусе 1,4 клетки.",
		"kind": "attack"
	},
	"m60": {
		"name": "Укрепление",
		"desc": "Щит на 25% максимальной прочности и +15 п. п. брони на 4 с.",
		"kind": "defense"
	},
	"bradley": {
		"name": "Быстрая серия",
		"desc": "Три попадания по 65% урона в ближайшие доступные цели.",
		"kind": "attack",
		"spirit": true
	},
	"abrams": {
		"name": "Стальной бастион",
		"desc": "Щит на 30% прочности себе и на 14% каждому из двух ближайших союзников на 4 с.",
		"kind": "defense"
	},
	"type59": {
		"name": "Стальной удар",
		"desc": "130% урона и оглушение цели на 1,5 с.",
		"kind": "attack"
	},
	"type63": {
		"name": "Форсаж",
		"desc": "Скорострельность +50% и скорость перемещения +30% на 4 с.",
		"kind": "defense",
		"spirit": true
	},
	"plz": {
		"name": "Заградительный огонь",
		"desc": "115% урона цели, 45% соседним противникам и снижение скорострельности на 35% на 3 с.",
		"kind": "attack"
	},
	"type96": {
		"name": "Второе дыхание",
		"desc": "Восстанавливает 22% своей максимальной прочности и повышает скорострельность на 35% на 4 с.",
		"kind": "defense",
		"spirit": true
	},
	"wz": {
		"name": "Ремонтный контур",
		"desc": "Восстанавливает 25% максимальной прочности двум наиболее раненым машинам своего взвода в радиусе 3,2 клетки (включая себя).",
		"kind": "heal"
	},
	"type99": {
		"name": "Двойной удар",
		"desc": "210% урона основной цели и 50% ближайшему другому противнику в радиусе 2,8 клетки.",
		"kind": "attack"
	},
	"leo1": {
		"name": "Дальномер",
		"desc": "Выстрел на 180% урона, на 3 с ослабляет броню.",
		"kind": "attack",
		"spirit": true
	},
	"luchs": {
		"name": "Наведение",
		"desc": "Удар на 90% и метка цели на 3 с.",
		"kind": "attack"
	},
	"pzh": {
		"name": "Дуплет",
		"desc": "Два попадания по 105% в одну цель.",
		"kind": "attack"
	},
	"leo4": {
		"name": "Клин",
		"desc": "Щит на 22% и усиление брони на 3 с.",
		"kind": "defense",
		"spirit": true
	},
	"berge": {
		"name": "Эвакуация",
		"desc": "Лечит наиболее повреждённую машину в радиусе на 28% и снимает оглушение.",
		"kind": "heal"
	},
	"leo7": {
		"name": "Снайпер",
		"desc": "240% урона по пристрелянной цели, иначе 170%.",
		"kind": "attack"
	},
	"cent": {
		"name": "Первый рубеж",
		"desc": "220% по цели выше половины HP, иначе 165%.",
		"kind": "attack",
		"spirit": true
	},
	"fv": {
		"name": "Скорая помощь",
		"desc": "Восстанавливает 35% HP цели ниже половины здоровья, иначе 20%.",
		"kind": "heal"
	},
	"as90": {
		"name": "Подавление",
		"desc": "145% цели, 40% по соседям. Замедляет перезарядку на 2 с.",
		"kind": "attack"
	},
	"chief": {
		"name": "Окоп",
		"desc": "Щит на 20% и усиление брони на 5 с.",
		"kind": "defense"
	},
	"warrior": {
		"name": "Помехи",
		"desc": "Удар на 155% и замедление перезарядки цели на 4 с.",
		"kind": "attack",
		"spirit": true
	},
	"chall": {
		"name": "Эскорт",
		"desc": "Щит на 24% себе и 23% ближайшему союзнику.",
		"kind": "defense"
	},
	"amx50": {
		"name": "Упор",
		"desc": "Удар на 120% и щит на 12% своего здоровья.",
		"kind": "attack"
	},
	"amx10": {
		"name": "Дозор",
		"desc": "Урон 100%, метка на 2,5 с и замедление перезарядки на 1 с.",
		"kind": "attack",
		"spirit": true
	},
	"caesar": {
		"name": "Сектор огня",
		"desc": "130% основной цели и 50% врагам в радиусе 1,5.",
		"kind": "attack"
	},
	"amx30": {
		"name": "Кассета",
		"desc": "Два попадания по 100% и ускорение стрельбы на 2 с.",
		"kind": "attack",
		"spirit": true
	},
	"dcl": {
		"name": "Техпомощь",
		"desc": "Лечит ближайшую повреждённую машину на 30% и даёт ей щит на 9%.",
		"kind": "heal"
	},
	"leclerc": {
		"name": "Связка",
		"desc": "Удар на 190% и ещё 55%, если рядом союзник.",
		"kind": "attack"
	}
}
const SHOP_ODDS = {
	"2": [
		84,
		16,
		0,
		0,
		0
	],
	"3": [
		69,
		23,
		8,
		0,
		0
	],
	"4": [
		49,
		24,
		24,
		3,
		0
	],
	"5": [
		37,
		23,
		30,
		9,
		1
	],
	"6": [
		26,
		21,
		34,
		15,
		4
	],
	"7": [
		17,
		19,
		34,
		22,
		8
	],
	"8": [
		10,
		18,
		30,
		26,
		16
	]
}
const XP_REQ = {
	"2": 3,
	"3": 5,
	"4": 7,
	"5": 9,
	"6": 12,
	"7": 16
}
const SPIRITS = {
	"spirit": {
		"name": "Боевой дух",
		"short": "Ярость",
		"icon": "⚡",
		"text": "Набор ярости",
		"threshold": [
			2,
			4,
			6
		],
		"values": [
			0.25,
			0.5,
			0.75
		]
	}
}
