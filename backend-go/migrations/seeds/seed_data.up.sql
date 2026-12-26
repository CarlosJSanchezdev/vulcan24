-- Seed de datos demo — paridad EXACTA con DatabaseSeeder + ServiceSeeder.
--   admin@roadassist.co / password
--   carlos@example.com / password  (+ Toyota Corolla 2022 ABC123)
--   juan@roadassist.co / password  (+ Technician "Mecánica general", 4.7110/-74.0721, 4.5)
-- Idempotente: se puede ejecutar más de una vez sin duplicar.
-- Las tarifas viven en seed_rates.up.sql (Laravel no las invoca; aquí sí).
BEGIN;

INSERT INTO users (name, email, password, phone, role, created_at, updated_at) VALUES
  ('Administrador',  'admin@roadassist.co', '$2a$12$vHyJv3WM50t4T1FBWcr5tOogZR.1.5275paaGJ3zi6OTmRHjBZxUK', '+573001234567', 'admin',      NOW(), NOW()),
  ('Carlos Sánchez', 'carlos@example.com',  '$2a$12$vHyJv3WM50t4T1FBWcr5tOogZR.1.5275paaGJ3zi6OTmRHjBZxUK', '+573001234568', 'client',     NOW(), NOW()),
  ('Juan Técnico',   'juan@roadassist.co',  '$2a$12$vHyJv3WM50t4T1FBWcr5tOogZR.1.5275paaGJ3zi6OTmRHjBZxUK', '+573001234569', 'technician', NOW(), NOW())
ON CONFLICT (email) DO NOTHING;

INSERT INTO vehicles (user_id, brand, model, year, plate, fuel_type, vehicle_type, created_at, updated_at)
SELECT u.id, 'Toyota', 'Corolla', 2022, 'ABC123', 'gasoline', 'car', NOW(), NOW()
FROM users u
WHERE u.email = 'carlos@example.com'
  AND NOT EXISTS (SELECT 1 FROM vehicles v WHERE v.user_id = u.id AND v.plate = 'ABC123');

INSERT INTO technicians (user_id, specialty, availability, latitude, longitude, rating, created_at, updated_at)
SELECT u.id, 'Mecánica general', TRUE, 4.7110, -74.0721, 4.5, NOW(), NOW()
FROM users u
WHERE u.email = 'juan@roadassist.co'
  AND NOT EXISTS (SELECT 1 FROM technicians t WHERE t.user_id = u.id);

-- ORDER BY el ordinal garantiza que los ids 1..8 coincidan con ServiceSeeder
-- de Laravel (sin él PostgreSQL puede asignar los seriales en otro orden).
INSERT INTO services (name, description, base_price, duration_minutes, is_active, created_at, updated_at)
SELECT v.name, v.description, v.base_price, v.duration_minutes, TRUE, NOW(), NOW()
FROM (VALUES
  (1, 'Reparación de pinchazos',   'Reparación de neumáticos pinchados o con fugas de aire', 25000.00, 30),
  (2, 'Cambio de llanta',          'Reemplazo completo de llanta por una de repuesto',        35000.00, 20),
  (3, 'Paso de corriente',         'Auxilio para arranque de batería descargada',            40000.00, 15),
  (4, 'Cambio de batería',         'Reemplazo de batería descargada o defectuosa',           80000.00, 25),
  (5, 'Diagnóstico rápido',        'Inspección y diagnóstico preliminar del vehículo',       30000.00, 20),
  (6, 'Mecánica ligera',           'Reparaciones menores: filtros, bujías, correas',         50000.00, 45),
  (7, 'Grúa',                      'Transporte del vehículo al taller más cercano',          60000.00, 60),
  (8, 'Mantenimiento preventivo',  'Cambio de aceite, filtro y revisión general',            75000.00, 40)
) AS v(ord, name, description, base_price, duration_minutes)
WHERE NOT EXISTS (SELECT 1 FROM services s WHERE s.name = v.name)
ORDER BY v.ord;

COMMIT;
