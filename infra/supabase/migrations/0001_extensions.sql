-- Gerekli extension'lar. Supabase'in yönetilen Postgres'i bunları zaten
-- paketliyor (bkz. CLAUDE.md §3) — burada sadece etkinleştiriyoruz.
create extension if not exists postgis;
create extension if not exists pgcrypto;
create extension if not exists vector;
create extension if not exists pg_trgm;
create extension if not exists pg_cron;
