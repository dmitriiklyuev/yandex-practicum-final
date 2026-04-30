/* Проект «Секреты Тёмнолесья»
 * Цель проекта: изучить влияние характеристик игроков и их игровых персонажей 
 * на покупку внутриигровой валюты «райские лепестки», а также оценить 
 * активность игроков при совершении внутриигровых покупок
 * 
 * Автор: Клюев Дмитрий Алексеевич
 * Дата: 26 августа 2025 
*/

-- Часть 1. Исследовательский анализ данных
-- Задача 1. Исследование доли платящих игроков 

-- 1.1. Доля платящих пользователей по всем данным:
--Рассчитываю долю платящих игроков по всем данным:
WITH table_players AS (
	SELECT COUNT(id) AS total_players,
	(SELECT COUNT(id) FROM fantasy.users WHERE payer = 1) AS total_paying_players 
	FROM fantasy.users 
) 
SELECT total_players,
	total_paying_players,
	total_paying_players::NUMERIC/total_players AS paying_players_share
FROM table_players;


-- 1.2. Доля платящих пользователей в разрезе расы персонажа:
--Изучаю, зависит ли доля платящих игроков от выбранной расы персонажа:
WITH table_total_paying_players_by_race AS (
	SELECT race,
	COUNT(*) AS total_paying_players_by_race 
	FROM fantasy.users 
	JOIN fantasy.race USING (race_id) 
	WHERE payer = 1 
	GROUP BY race
)
SELECT DISTINCT race, 
	total_paying_players_by_race,
	COUNT(*) OVER(PARTITION BY race_id) AS total_players_by_race,
	total_paying_players_by_race::NUMERIC/ COUNT(*) OVER(PARTITION BY race_id) AS paying_players_share_by_race
FROM fantasy.users 
JOIN fantasy.race USING (race_id) 
JOIN  table_total_paying_players_by_race USING (race);


-- Задача 2. Исследование внутриигровых покупок
-- 2.1. Статистические показатели по полю amount:
-- Получaю основные статистические показатели по полю покупки amount:
SELECT COUNT(*) AS total_purchases,
	SUM(amount) AS total_amount,
	MIN(amount) AS min_amount,
	MAX(amount) AS max_amount,
	AVG(amount) AS avg_amount,
	PERCENTILE_DISC(0.5) WITHIN GROUP (ORDER BY amount) AS perc50_amount,
	STDDEV(amount) AS stand_dev_amount
FROM fantasy.events;


-- 2.2: Аномальные нулевые покупки:
--Работаю с покупками нулевой стоимости:
WITH table_purchases AS (
	SELECT COUNT(*) AS total_purchases,
	(SELECT COUNT(*) AS zero_amount_purchases FROM fantasy.events WHERE amount = 0)
	FROM fantasy.events
) 
SELECT zero_amount_purchases,
	zero_amount_purchases::NUMERIC/total_purchases AS zero_amount_purchases_share
FROM table_purchases;




-- 2.3: Популярные эпические предметы:
--Изучаю популярность эпических предметов:
WITH table_total_purchases_by_item AS (
	SELECT DISTINCT item_code,
		game_items,
		COUNT(*) OVER(PARTITION BY item_code) AS total_purchases_by_item
	FROM fantasy.events e
	RIGHT JOIN fantasy.items i USING (item_code)
	WHERE amount > 0
	ORDER BY total_purchases_by_item DESC 
),
table_purchases_share_by_item AS (
	SELECT *,
	total_purchases_by_item::NUMERIC/(SELECT COUNT(*) FROM fantasy.events) AS purchases_share_by_item
	FROM table_total_purchases_by_item
),
table_players_share AS (
	SELECT game_items,
		COUNT(DISTINCT id)  AS total_players_by_item,
		COUNT(DISTINCT id)::NUMERIC/(SELECT COUNT(DISTINCT id) FROM fantasy.users JOIN fantasy.events USING (id) WHERE payer = 1 AND amount > 0) AS players_share_by_item --посчитал долю игроков по-новому
	FROM fantasy.users u 
	LEFT JOIN fantasy.events USING (id)
	RIGHT JOIN fantasy.items USING (item_code)
	WHERE payer = 1 AND amount > 0
	GROUP BY game_items
) 
SELECT item_code,
	game_items,    
	total_purchases_by_item,
	purchases_share_by_item,
	players_share_by_item
FROM table_purchases_share_by_item
JOIN table_players_share USING (game_items);


  

-- Часть 2. Решение ad hoc-задачи
-- Задача: Зависимость активности игроков от расы персонажа:
WITH table_total_players_by_race AS (
	SELECT race,
	COUNT(*) AS total_players_by_race
	FROM fantasy.users 
	JOIN fantasy.race USING (race_id)
	GROUP BY race
),
table_total_players_with_purchase_by_race AS (
	SELECT race,
	COUNT(DISTINCT id) AS total_players_with_purchase_by_race
	FROM fantasy.events   
	JOIN fantasy.users USING (id)
	JOIN fantasy.race USING (race_id)
	WHERE amount > 0
	GROUP BY race
),
table_total_paying_players_by_race AS (
	SELECT race,
	COUNT(DISTINCT id) AS total_paying_players_by_race --посчитал именно число игроков,а не записей
	FROM fantasy.users 
	JOIN fantasy.race USING (race_id)
	JOIN fantasy.events USING (id)
	WHERE payer = 1 AND amount > 0 --отфильтровал в числителе игроков с ненулевыми покупками
	GROUP BY race
),
table1_avg_info AS (
SELECT race, 
AVG(total_purchases_by_player) AS avg_purchases_by_player
FROM  (
SELECT race,
	COUNT(*) AS total_purchases_by_player
	FROM fantasy.events   
	JOIN fantasy.users USING (id)
	JOIN fantasy.race USING (race_id)
	WHERE amount > 0
	GROUP BY race, id
) AS table_total_purchases_by_player
GROUP BY race 
),
table2_avg_info AS (	
SELECT race, AVG(avg_amount_by_player) AS avg_amount_by_player , AVG(total_amount_by_player) AS avg_total_amount_by_player
FROM (SELECT race,
	AVG(amount) AS avg_amount_by_player,
	SUM(amount) AS total_amount_by_player
	FROM fantasy.events   
	JOIN fantasy.users USING (id)
	JOIN fantasy.race USING (race_id)
	WHERE amount > 0 
	GROUP BY race,id
) AS table_total_amount_by_player
GROUP BY race
)
SELECT t1.race,
	total_players_by_race,
	total_players_with_purchase_by_race,
	total_players_with_purchase_by_race::NUMERIC/total_players_by_race AS players_with_purchase_share_by_race,
	total_paying_players_by_race::NUMERIC/total_players_with_purchase_by_race AS paying_players_share_by_race,
	avg_purchases_by_player,
	avg_amount_by_player,
	avg_total_amount_by_player
FROM table_total_players_with_purchase_by_race AS t1
JOIN table_total_paying_players_by_race USING (race)
JOIN table1_avg_info USING (race)
JOIN table2_avg_info USING (race)
JOIN table_total_players_by_race USING (race) 
	 


