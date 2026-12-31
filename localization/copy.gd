extends RefCounted

const TEXT := {
	"play": ["Играть","Play"],
	"locations": ["Локации","Locations"],
	"collection": ["Коллекция камней","Stone collection"],
	"records": ["Рекорды","Records"],
	"achievements": ["Достижения","Achievements"],
	"settings": ["Настройки","Settings"],
	"mode": ["Режим игры","Game mode"],
	"menu": ["Главное меню","Main menu"],
	"again": ["Ещё бросок","Throw again"],
	"continue": ["Продолжить","Resume"],
	"pause": ["Пауза","Paused"],
	"back": ["Назад","Back"],
	"select": ["Выбрать","Select"],
	"selected": ["Выбрано","Selected"],
	"open": ["Открыть","Unlock"],
	"best": ["Лучший","Best"],
	"new": ["Новый рекорд","New record"],
	"nice": ["Идеально!","Perfect!"],
	"summary": ["Итог броска","Throw result"],
	"skips": ["Отскоки","Skips"],
	"combo": ["Комбо","Combo"],
	"distance": ["Расстояние","Distance"],
	"perfects": ["Идеальные","Perfect"],
	"score": ["Очки","Score"],
	"series": ["За серию","Session"],
	"accuracy": ["Точность","Accuracy"],
	"throws": ["Броски","Throws"],
	"total": ["Всего пройдено","Total distance"],
	"history": ["Лучшие броски","Top throws"],
	"stats": ["Статистика","Statistics"],
	"empty": ["Сделай первый бросок","Make your first throw"],
	"goal": ["Цели режима","Mode goals"],
	"start": ["Начать","Start"],
	"swipe": ["Проведи вверх и отпусти","Swipe up and release"],
	"steer": ["Длина жеста задаёт силу броска","Swipe further to throw harder"],
	"tap": ["Коснись экрана при ударе о воду","Tap as the stone hits the water"],
	"timing": ["Лови момент, когда круги совпадут","Tap when the rings meet"],
	"launch": ["Отпусти для броска","Release to throw"],
	"miss": ["Нажимай, когда круги совпадают","Tap when the rings meet"],
	"speed": ["Скорость","Speed"],
	"bounce": ["Отскок","Bounce"],
	"control": ["Точность","Control"],
	"music": ["Музыка","Music"],
	"ambient": ["Звуки природы","Nature"],
	"sfx": ["Эффекты","Effects"],
	"haptic": ["Вибрация","Haptics"],
	"shake": ["Тряска камеры","Camera shake"],
	"quality": ["Графика","Graphics"],
	"language": ["Язык","Language"],
	"fps": ["Частота кадров","Frame rate"],
	"tutorial": ["Повторить обучение","Replay tutorial"],
	"on": ["Вкл.","On"],
	"off": ["Выкл.","Off"],
	"earned": ["Награда","Reward"],
	"daily": ["Задания дня","Daily goals"],
	"challenge": ["Испытания","Challenges"],
	"insufficient": ["Нужно ещё %d монет","Earn %d more coins"],
	"shore": ["Вернуться на берег","Return to shore"],
	"relax": ["На берегу","By the water"],
	"m": ["м","m"],
	"g": ["г","g"]
}
const LOCATIONS := [
	["Озеро на закате","Sunset Lake"],["Лесная река","Forest River"],
	["Тропическое море","Tropical Sea"],["Снежные вершины","Snow Peaks"],["Арктика","Arctic Coast"]
]
const MODES := [
	["Классика","Classic"],["Бесконечный","Endless"],["Антистресс","Relax"],
	["Испытания","Challenges"],["Задания дня","Daily goals"]
]
const DETAILS := [
	["Побей рекорд дальности","Set a new distance record"],
	["Копи очки и комбо за серию бросков","Build a combo across throws"],
	["Свободные броски с автоотскоком","Free throws with automatic skips"],
	["Выполняй цели и получай монеты","Complete goals and earn coins"],
	["Новые цели каждый день","A new set of goals every day"]
]
const RARITY := [
	["Обычный","Common"],["Необычный","Uncommon"],["Редкий","Rare"],
	["Эпический","Epic"],["Легендарный","Legendary"]
]
const QUALITY := [
	["Авто","Auto"],["Эконом","Low"],["Средняя","Medium"],["Высокая","High"]
]