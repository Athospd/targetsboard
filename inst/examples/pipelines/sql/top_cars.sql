-- The five most fuel-efficient cars (targets_database.R, #299).
SELECT model, mpg, cyl, hp
FROM cars
ORDER BY mpg DESC
LIMIT 5
