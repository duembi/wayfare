-- Lokal geliştirme veritabanı için gerekli extension'lar.
-- Supabase'in yönetilen Postgres'i bunları zaten hazır getiriyor; burada aynı
-- setup'ı lokalde tekrarlıyoruz (bkz. CLAUDE.md §3).
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- pg_cron: shared_preload_libraries üzerinden yüklenir (bkz. docker-compose.yml
-- db servisinin `command:` alanı), CREATE EXTENSION burada onu aktive eder.
CREATE EXTENSION IF NOT EXISTS pg_cron;
