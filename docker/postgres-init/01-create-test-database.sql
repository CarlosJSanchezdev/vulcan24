-- Se ejecuta SOLO la primera vez que se inicializa el volumen de Postgres
-- (docker-entrypoint-initdb.d). En un entorno ya creado, créala a mano:
--   docker compose exec postgres createdb -U postgres roadassist_test
--
-- La usan los tests: phpunit.xml fija DB_DATABASE=roadassist_test para que
-- RefreshDatabase (migrate:fresh) no pueda vaciar la base de datos de desarrollo.
CREATE DATABASE roadassist_test OWNER postgres;
