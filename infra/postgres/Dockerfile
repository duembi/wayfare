# postgis/postgis:16-3.4 pgvector ve pg_cron'u içermez (Supabase'in yönetilen
# Postgres'i bunları hazır getirir, ama lokal image'da yok) — PGDG apt paketleriyle
# üstüne ekliyoruz. bkz. CLAUDE.md §3: "Postgres 16 + PostGIS 3.4 + pgcrypto +
# pgvector + pg_trgm + pg_cron".
FROM postgis/postgis:16-3.4

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
       postgresql-contrib \
       postgresql-16-pgvector \
       postgresql-16-cron \
    && rm -rf /var/lib/apt/lists/*
