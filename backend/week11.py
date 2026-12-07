"""MCS4302 Week 11 - backend endpoints under /w11 (phone as IoT gateway).

The phone forwards what it learns from the wristband to the server:
  - one SUMMARY every 5 s (instead of every raw reading: gateway aggregation),
  - an ALERT when its edge rule fires.
It also asks the server for the time, to line up the phone clock with the laptop clock.

Add to your main.py:
    from week11 import router as week11_router
    app.include_router(week11_router)
or run on its own:
    uvicorn week11:app --host 0.0.0.0 --port 8000

You do not need to change this file.
"""
import time
from typing import List

from fastapi import APIRouter, FastAPI
from pydantic import BaseModel, Field

router = APIRouter(prefix="/w11", tags=["week11"])


class Summary(BaseModel):
    from_seq: int
    to_seq: int
    count: int = Field(ge=0)
    avg_hr: float
    max_hr: int


class Alert(BaseModel):
    seq: int
    hr: int
    t_ms: int
    rule: str = "hr>120 for 3 readings"


_summaries: List[Summary] = []
_alerts: List[Alert] = []
_requests = {"summary": 0, "alert": 0}


@router.get("/time")
def server_time():
    """Laptop clock in milliseconds (same clock the wristband simulator uses)."""
    return {"t_ms": int(time.time() * 1000)}


@router.post("/summary")
def post_summary(s: Summary):
    _requests["summary"] += 1
    _summaries.append(s)
    return {"ok": True}


@router.post("/alerts")
def post_alert(a: Alert):
    _requests["alert"] += 1
    _alerts.append(a)
    return {"ok": True}


@router.get("/stats")
def stats():
    readings = sum(s.count for s in _summaries)
    return {
        "summaries": len(_summaries),
        "readings_covered": readings,
        "alerts": len(_alerts),
        "uplink_requests": _requests["summary"] + _requests["alert"],
        "last_alert": _alerts[-1] if _alerts else None,
    }


@router.post("/reset")
def reset():
    _summaries.clear()
    _alerts.clear()
    _requests.update(summary=0, alert=0)
    return {"ok": True}


app = FastAPI(title="MCS4302 Week 11")
app.include_router(router)
