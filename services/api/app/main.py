"""Wayfare API — minimal iskelet.

Faz 0'da yalnızca healthcheck var. Rota proxy'si ve AI pipeline'ı ileriki
fazlarda buraya eklenecek (bkz. docs/01_MIMARI_VE_TEKNOLOJI.md).
"""

from fastapi import FastAPI

app = FastAPI(title="Wayfare API")


@app.get("/health")
def health() -> dict[str, str]:
    """Docker healthcheck ve yükleme dengeleyiciler için canlılık kontrolü."""
    return {"status": "ok"}
