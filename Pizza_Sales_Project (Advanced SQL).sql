use pizza_project;

-- Q1. Find the total revenue generated per pizza category, and show what percentage each category contributes to overall revenue.

WITH tr AS (SELECT pt.name, ROUND(SUM(od.quantity * p.price), 1) as total_revenue
			FROM pizza_types pt LEFT JOIN pizzas p ON pt.pizza_type_id = p.pizza_type_id
								LEFT JOIN order_details od ON p.pizza_id = od.pizza_id
			GROUP BY pt.name)

SELECT name, total_revenue, ROUND(total_revenue/SUM(total_revenue) OVER()*100, 1) AS revenue_pct
FROM tr

-- 2.	Find the top 3 most ordered pizza sizes on weekends vs weekdays. Which size dominates each?

WITH dt AS (SELECT 
			CASE WHEN DAYOFWEEK(o.order_date) IN (1,7) THEN 'Weekend' ELSE 'Weekday' END AS day_type, p.size, SUM(od.quantity) AS total_qty
			FROM order_details od LEFT JOIN orders o ON o.order_id = od.order_id
								  LEFT JOIN pizzas p ON od.pizza_id = p.pizza_id
			GROUP BY day_type, p.size
			ORDER BY day_type ASC, total_qty DESC),

q_rank AS (SELECT day_type, size, total_qty, DENSE_RANK() OVER(PARTITION BY day_type ORDER BY total_qty DESC) AS qty_rank
		   FROM dt)

SELECT day_type, size
FROM q_rank
WHERE qty_rank BETWEEN 1 AND 3


-- 3.	Identify the peak hour of the day with the highest number of orders, and the average order value during that hour.
SELECT 
    HOUR(o.order_time) AS hour_of_day,
    COUNT(DISTINCT o.order_id) AS order_cnt,
    ROUND(SUM(od.quantity * p.price), 1) AS total_revenue,
    ROUND(SUM(od.quantity * p.price) / COUNT(DISTINCT o.order_id),
            1) AS avg_order_value
FROM
    orders o
        LEFT JOIN
    order_details od ON o.order_id = od.order_id
        LEFT JOIN
    pizzas p ON od.pizza_id = p.pizza_id
GROUP BY hour_of_day
ORDER BY order_cnt DESC
LIMIT 1


-- 4.	Find all pizzas that have never been ordered. Display their name, category and price.

SELECT pt.name, pt.category, p.price, od.order_id
FROM pizza_types pt LEFT JOIN pizzas p ON pt.pizza_type_id = p. pizza_type_id
					LEFT JOIN order_details od ON p.pizza_id = od.pizza_id
WHERE od.order_id IS NULL

-- 5. Find the most expensive pizza in each category that was ordered at least 50 times.

WITH oc AS (SELECT pt.category, pt.name, p.price, COUNT(DISTINCT od.order_id) AS order_cnt, 
DENSE_RANK() OVER(PARTITION BY pt.category ORDER BY p.price DESC) AS p_rank
FROM pizza_types pt INNER JOIN pizzas p ON pt.pizza_type_id = p. pizza_type_id
					INNER JOIN order_details od ON p.pizza_id = od.pizza_id
GROUP BY pt.category, pt.name, p.price
HAVING order_cnt >= 50)

SELECT category, name, price, order_cnt
FROM oc 
WHERE p_rank = 1

-- 6 List the top 5 best-selling pizzas by revenue for each category.

WITH cat_rev AS (SELECT pt.category, pt.name, ROUND(SUM(od.quantity * p.price), 1) AS total_revenue, 
				 DENSE_RANK() OVER(PARTITION BY pt.category ORDER BY SUM(od.quantity * p.price) DESC) AS rev_rank
				 FROM pizza_types pt LEFT JOIN pizzas p ON pt.pizza_type_id = p.pizza_type_id
									 LEFT JOIN order_details od ON p.pizza_id = od.pizza_id
				 GROUP BY pt.category, pt.name)

SELECT category, name, total_revenue
FROM cat_rev
WHERE rev_rank BETWEEN 1 AND 5

-- 7. Find orders where customers ordered pizzas from more than 2 different categories in a single order.

SELECT 
    od.order_id, COUNT(DISTINCT pt.category) AS category_count
FROM
    order_details od
        LEFT JOIN
    pizzas p ON od.pizza_id = p.pizza_id
        LEFT JOIN
    pizza_types pt ON p.pizza_type_id = pt.pizza_type_id
GROUP BY od.order_id
HAVING category_count > 2
ORDER BY category_count DESC

select count(distinct order_id) from orders

-- 8. Rank pizzas by total revenue within each category using RANK(). Show the top ranked pizza per category.

WITH cte AS (SELECT pt.category, pt.name, ROUND(SUM(od.quantity * p.price), 2) AS total_revenue, 
RANK() OVER(PARTITION BY pt.category ORDER BY SUM(od.quantity * p.price) DESC) AS rev_rank
FROM pizza_types pt LEFT JOIN pizzas p ON pt.pizza_type_id = p.pizza_type_id
								LEFT JOIN order_details od ON p.pizza_id = od.pizza_id
GROUP BY pt.category, pt.name)

SELECT category, name, total_revenue, rev_rank
FROM cte
WHERE rev_rank = 1

-- 9. Calculate the running total of revenue month by month throughout the year.

SELECT MONTH(o.order_date) as month, ROUND(SUM(od.quantity * p.price), 1) total_revenue, 
	   ROUND(SUM(SUM(od.quantity*p.price)) OVER(ORDER BY MONTH(o.order_date) ASC), 1) AS cumulative_revenue
FROM orders o LEFT JOIN order_details od ON o.order_id = od.order_id
			  LEFT JOIN pizzas p ON od.pizza_id = p.pizza_id
GROUP BY month


-- 10. For each pizza, show its revenue and the revenue of the previous month. Calculate the month-over-month change.

WITH mon_rev AS (SELECT pt.name, MONTH(o.order_date) AS monthly, SUM(od.quantity * p.price) AS revenue, 
LAG(SUM(od.quantity * p.price)) OVER(PARTITION BY pt.name ORDER BY MONTH(o.order_date) ASC) AS monthly_rev
FROM pizza_types pt INNER JOIN pizzas p ON pt.pizza_type_id = p.pizza_type_id
								INNER JOIN order_details od ON p.pizza_id = od.pizza_id
								INNER JOIN orders o ON od.order_id = o.order_id
GROUP BY pt.name, monthly)

SELECT name, monthly, revenue, monthly_rev, (revenue - monthly_rev) AS mom_change
FROM mon_rev

-- 11. Assign a row number to each order within each month ordered by order time. Find the first order placed every month.
USE pizza_project;
SELECT MONTH(order_date) AS MONTH, order_time, order_id, ROW_NUMBER() OVER(PARTITION BY MONTH(order_date) ORDER BY MONTH(order_date), order_time ASC) AS ord_num
FROM orders

-- 12. Find the 3-month moving average of total orders to identify sales trends.
SELECT MONTH(order_date) AS MONTH, COUNT(order_id) AS total_orders, 
ROUND(AVG(COUNT(order_id)) OVER(ORDER BY MONTH(order_date) ASC ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 1) AS 3m_mavg
FROM orders
GROUP BY Month
ORDER BY Month ASC

-- 13. Using a CTE, find the busiest day of each month (day with most orders) and its total revenue.

WITH day_info AS (SELECT order_id, MONTH(order_date) AS month, DAYNAME(order_date) AS day_name
				  FROM orders),

ord_r AS (SELECT di.month, di.day_name, COUNT(DISTINCT di.order_id) AS ord_cnt, SUM(od.quantity * p.price) AS total_revenue, 
		  DENSE_RANK() over(PARTITION BY di.month ORDER BY COUNT(DISTINCT di.order_id) DESC) AS ord_rank
		  FROM day_info di INNER JOIN order_details od ON di.order_id = od.order_id
						 INNER JOIN pizzas p ON od.pizza_id = p.pizza_id
		  WHERE di.day_name IS NOT NULL
		  GROUP BY di.month, di.day_name)

SELECT MONTH, day_name, ord_cnt, ROUND(total_revenue,1) AS tot_rev
FROM ord_r
WHERE ord_rank = 1

-- 14. Using multiple CTEs, classify pizzas as "High", "Medium", or "Low" sellers based on order quantity, 
-- then calculate the revenue contribution of each class.

WITH p_qty as (SELECT pt.pizza_type_id, pt.name, COUNT(DISTINCT od.order_id) AS order_qty, 
			   ROUND(SUM(od.quantity * p.price), 1) AS total_revenue
			   FROM pizza_types pt INNER JOIN pizzas p ON pt.pizza_type_id = p.pizza_type_id
								   INNER JOIN order_details od ON p.pizza_id = od.pizza_id
			   GROUP BY pt.pizza_type_id, pt.name
			   ORDER BY order_qty DESC),

			   class AS (SELECT pizza_type_id, name, order_qty, total_revenue,
			   CASE
			   WHEN order_qty > 2000 THEN 'High'
			   WHEN order_qty BETWEEN 1001 AND 2000 THEN 'Medium'
			   ELSE 'Low' END AS seller_type
			   FROM p_qty)

SELECT seller_type, ROUND(SUM(total_revenue) / SUM(SUM(total_revenue)) OVER() *100, 1) AS revenue_percentage
FROM class 
GROUP BY seller_type

-- 15. Using a CTE with a window function, find which pizza had the biggest 
-- single-month revenue drop compared to its previous month.

WITH p_report AS (SELECT pt.name, MONTH(o.order_date) AS Month, ROUND(SUM(od.quantity * p.price), 1) AS revenue, 
				  ROUND(LAG (SUM(od.quantity * p.price)) OVER(PARTITION BY pt.name ORDER BY MONTH(o.order_date) ASC), 1) AS premon_rev, 
				  SUM(od.quantity * p.price) - LAG (SUM(od.quantity * p.price)) OVER(PARTITION BY pt.name ORDER BY MONTH(o.order_date) ASC) AS m_o_m_diff
				  FROM pizza_types pt INNER JOIN pizzas p ON pt.pizza_type_id = p.pizza_type_id
									INNER JOIN order_details od ON p.pizza_id = od.pizza_id
									INNER JOIN orders o ON od.order_id = o.order_id
				  GROUP BY pt.name, Month)

Select name, Month, revenue, premon_rev, m_o_m_diff
from p_report
where m_o_m_diff is not null
order by m_o_m_diff asc
limit 1

-- 16. Create a pivot-style report showing total orders for each pizza size (S, M, L, XL) 
-- broken down by category in a single row per category.

SELECT pt.category, 
COUNT(CASE WHEN p.size = 'S' THEN 1 ELSE NULL END) AS S,
COUNT(CASE WHEN p.size = 'M' THEN 1 ELSE NULL END) AS M,
COUNT(CASE WHEN p.size = 'L' THEN 1 ELSE NULL END) AS L,
COUNT(CASE WHEN p.size = 'XL' THEN 1 ELSE NULL END) AS XL
FROM pizza_types pt INNER JOIN pizzas p ON pt.pizza_type_id = p.pizza_type_id
								INNER JOIN order_details od ON p.pizza_id = od.pizza_id
								INNER JOIN orders o ON od.order_id = o.order_id
GROUP BY pt.category


-- 17. Find months where revenue was above the yearly average. Label them as "Above Average" or "Below Average".
USE pizza_project;

WITH mon_cte AS (SELECT MONTH(o.order_date) AS by_month, ROUND(SUM(od.quantity * p.price), 1) AS monthly_revenue
				 FROM orders o INNER JOIN order_details od ON o.order_id = od.order_id
							   INNER JOIN pizzas p ON od.pizza_id = p.pizza_id
				 GROUP BY by_month)

SELECT by_month, monthly_revenue, ROUND(AVG(monthly_revenue) OVER(), 2) AS yearly_avg,
CASE WHEN monthly_revenue > AVG(monthly_revenue) OVER() THEN 'Above Average' ELSE 'Below Average' END AS rev_label
FROM mon_cte

-- 18. Segment orders into time slots: Morning (8–12), Afternoon (12–16), 
-- Evening (16–20), Night (20–23). Find the most popular pizza in each time slot.
-- Popularity by revenue
WITH ts AS (SELECT order_id, 
			CASE 
			WHEN HOUR(order_time) >= 8 AND HOUR(order_time) < 12 THEN 'Morning'
			WHEN HOUR(order_time) >= 12 AND HOUR(order_time) < 16 THEN 'Afternoon'
			WHEN HOUR(order_time) >= 16 AND HOUR(order_time) < 20 THEN 'Evening'
			WHEN HOUR(order_time) >= 20 AND HOUR(order_time) <=23 THEN 'Night'
			ELSE NULL END AS time_slots
			FROM orders),

time_slot_pop AS (SELECT 
				  ts.time_slots, pt.name, SUM(od.quantity * p.price) AS revenue, 
				  DENSE_RANK() OVER(PARTITION BY ts.time_slots ORDER BY SUM(od.quantity * p.price) DESC) AS pop_pizza
				  FROM ts ts INNER JOIN order_details od ON ts.order_id = od.order_id
						     INNER JOIN pizzas p ON od.pizza_id = p.pizza_id
							 INNER JOIN pizza_types pt ON p.pizza_type_id = pt.pizza_type_id
				  GROUP BY ts.time_slots, pt.name)

Select time_slots, name, revenue
from time_slot_pop
where pop_pizza = 1


-- Popularity by order count

WITH ts AS (SELECT order_id, 
			CASE 
			WHEN HOUR(order_time) >= 8 AND HOUR(order_time) < 12 THEN 'Morning'
			WHEN HOUR(order_time) >= 12 AND HOUR(order_time) < 16 THEN 'Afternoon'
			WHEN HOUR(order_time) >= 16 AND HOUR(order_time) < 20 THEN 'Evening'
			WHEN HOUR(order_time) >= 20 AND HOUR(order_time) <=23 THEN 'Night'
			ELSE NULL END AS time_slots
			FROM orders),

time_slot_pop AS (SELECT 
				  ts.time_slots, pt.name, COUNT(DISTINCT ts.order_id) AS order_count, 
				  DENSE_RANK() OVER(PARTITION BY ts.time_slots ORDER BY COUNT(DISTINCT ts.order_id) DESC) AS pop_pizza
				  FROM ts ts INNER JOIN order_details od ON ts.order_id = od.order_id
						     INNER JOIN pizzas p ON od.pizza_id = p.pizza_id
						     INNER JOIN pizza_types pt ON p.pizza_type_id = pt.pizza_type_id
				  GROUP BY ts.time_slots, pt.name)

SELECT time_slots, name, order_count
FROM time_slot_pop
WHERE pop_pizza = 1

-- 19. Find the month-over-month revenue growth rate (%) for each pizza category. 
-- Which category had the highest growth in the last month?

WITH m_o_m AS (SELECT pt.category, MONTH(o.order_date) AS order_month, SUM(od.quantity * p.price) AS revenue,
			   LAG(SUM(od.quantity * p.price)) OVER(PARTITION BY pt.category ORDER BY MONTH(o.order_date) ASC) AS rev_rank
			   FROM pizza_types pt INNER JOIN pizzas p ON pt.pizza_type_id = p.pizza_type_id
								   INNER JOIN order_details od ON p.pizza_id = od.pizza_id
								   INNER JOIN orders o ON od.order_id = o.order_id
			   GROUP BY pt.category, order_month)

SELECT category, order_month, ROUND(revenue, 1) AS Revenue, ROUND(rev_rank) AS Revenue_rank, 
ROUND((revenue/rev_rank -1)*100, 1) AS m_o_m_growth
FROM m_o_m
WHERE order_month = 12

-- 20. Build a complete sales performance report: for each pizza show total orders, 
-- total revenue, revenue rank within its category, % contribution to category revenue, 
-- and whether it is above or below the category average revenue.

WITH rr AS (SELECT pt.category, pt.name, COUNT(DISTINCT o.order_id) order_count, 
			ROUND(SUM(od.quantity * p.price), 1) AS total_revenue, 
			DENSE_RANK() OVER(PARTITION BY pt.category ORDER BY SUM(od.quantity * p.price) DESC) AS revenue_rank,
			ROUND(SUM(od.quantity * p.price)/SUM(SUM(od.quantity * p.price)) OVER(PARTITION BY pt.category)*100, 1) AS percent_cont,
			AVG(SUM(od.quantity * p.price)) OVER(PARTITION BY pt.category) AS category_avg
			FROM pizza_types pt INNER JOIN pizzas p on pt.pizza_type_id = p.pizza_type_id
								INNER JOIN order_details od on p.pizza_id = od.pizza_id
								INNER JOIN orders o on od.order_id = o.order_id
			GROUP BY pt.category, pt.name)
 
SELECT category, name, order_count, total_revenue, revenue_rank, percent_cont, category_avg, 
	   CASE WHEN total_revenue > category_avg THEN 'Above Average' ELSE 'Below Average' END AS avg_label
FROM rr
ORDER BY category, revenue_rank 



