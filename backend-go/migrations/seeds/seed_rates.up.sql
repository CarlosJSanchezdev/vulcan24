-- Seed de tarifas — paridad EXACTA con RateSeeder (7 tarifas).
-- valores: base / per_km / per_hour; recargos: 25% nocturno, 15% fin de semana.
-- effective_from queda NULL (RateSeeder no lo setea) y createdAt/updatedAt = NOW()
-- (Eloquent los rellena; sin esto Go emitía el timestamp cero).
-- ORDER BY el ordinal fija los ids 1..7 en el mismo orden que RateSeeder.
-- Idempotente por service_id activo (disparo del bug #23 de Laravel:
-- DatabaseSeeder no invocaba RateSeeder — siempre incluimos esta en el seed).
INSERT INTO rates (service_id, base_price, per_km_price, per_hour_price, night_surcharge_pct, weekend_surcharge_pct, active, effective_from, created_at, updated_at)
SELECT s.id, v.base_price, v.per_km_price, v.per_hour_price, 25.0, 15.0, TRUE, NULL, NOW(), NOW()
FROM (VALUES
  (1, 'Cambio de batería',         80000.00, 1500.00, 20000.00),
  (2, 'Reparación de pinchazos',   60000.00, 1000.00, 15000.00),
  (3, 'Diagnóstico rápido',        40000.00,  500.00, 10000.00),
  (4, 'Mecánica ligera',          100000.00, 2000.00, 30000.00),
  (5, 'Mantenimiento preventivo', 120000.00, 2000.00, 35000.00),
  (6, 'Paso de corriente',         50000.00, 1000.00, 12000.00),
  (7, 'Grúa',                     150000.00, 3000.00, 40000.00)
) AS v(ord, name, base_price, per_km_price, per_hour_price)
JOIN services s ON s.name = v.name
WHERE NOT EXISTS (
  SELECT 1 FROM rates r WHERE r.service_id = s.id AND r.active = TRUE
)
ORDER BY v.ord;
