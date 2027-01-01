extends RefCounted

# Achievement progress is derived from persistent stats. Challenge progress
# keeps the best single throw; daily goals sum throws in the daily mode.
# metric, target, award, Russian title, English title
const MILESTONES := [
	["throws", 1, 10, "Первый бросок", "First cast"],
	["total_skips", 25, 16, "Рябь · отскоки", "Ripples · skips"],
	["best_combo", 4, 25, "В ритме · комбо", "In rhythm · combo"],
	["best_distance", 100, 25, "За горизонт · метры", "Horizon · meters"],
	["total_perfects", 30, 30, "Точно в цель · идеально", "On target · perfects"],
	["best_skips", 15, 40, "По воде · отскоки", "Skipping · bounces"],
	["total_distance", 3000, 55, "Путешествие · метры", "Journey · meters"],
	["throws", 50, 60, "Завсегдатай · броски", "Regular · casts"],
	["best_score", 2000, 75, "На вершине · очки", "Summit · points"],
	["surf_count", 1, 15, "Первое скольжение", "First glide"],
	["perfect_contact", 1, 15, "Идеальное касание", "Perfect contact"],
	["best_count", 3, 35, "Три скольжения за бросок", "Three glides in one cast"],
	["best_count", 5, 65, "Пять скольжений за бросок", "Five glides in one cast"],
	["diamonds", 1, 45, "Первый алмаз", "First diamond"],
	["minerals", 50, 180, "Все минералы", "All minerals"],
	["visited_lake", 1, 12, "Заброшенное озеро", "Abandoned Lake"],
	["distance_record", 1, 10, "Личный рекорд", "Personal best"],
]
const TRIALS := [
	["skips", 5, 15, "Пять отскоков", "Five skips"],
	["distance", 95, 20, "Дальность · метры", "Distance · meters"],
	["accuracy", 75, 25, "Точность · % (4+ отскока)", "Accuracy · % (4+ skips)"],
	["combo", 3, 25, "Идеальные подряд", "Perfect streak"],
	["perfects", 7, 35, "Идеальные касания", "Perfect skips"],
	["score", 950, 45, "Мастерство · очки", "Mastery · points"],
	["distance", 200, 50, "Дальний бросок · метры", "Long throw · meters"],
	["combo", 10, 70, "Десять идеальных подряд", "Ten perfect in a row"],
]
# metric, minimum, step, Russian title, English title
const DAILY := [
	["throws", 3, 1, "Броски за день", "Casts today"],
	["perfects", 4, 2, "Идеальные за день", "Perfects today"],
	["distance", 140, 50, "Метры за день", "Meters today"],
	["skips", 14, 4, "Отскоки за день", "Skips today"],
	["score", 460, 180, "Очки за день", "Points today"],
]
