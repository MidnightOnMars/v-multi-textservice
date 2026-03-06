from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
from typing import Literal

app = FastAPI()


class HealthResponse(BaseModel):
    status: Literal["ok"] = "ok"


class AnalyzeRequest(BaseModel):
    text: str = Field(..., description="The text to analyze. May be empty.")


class AnalyzeResponse(BaseModel):
    word_count: int
    char_count: int
    sentence_count: int


class TransformRequest(BaseModel):
    text: str = Field(..., description="The text to transform.")
    operation: str = Field(..., description="The transformation to apply.")


class TransformResponse(BaseModel):
    result: str


@app.get("/health", response_model=HealthResponse)
def health_check():
    return {"status": "ok"}


@app.post("/analyze", response_model=AnalyzeResponse)
def analyze(req: AnalyzeRequest):
    text = req.text
    word_count = len(text.split())
    char_count = len(text)
    sentence_count = sum(1 for c in text if c in ".!?")
    return {
        "word_count": word_count,
        "char_count": char_count,
        "sentence_count": sentence_count,
    }


@app.post("/transform", response_model=TransformResponse)
def transform(req: TransformRequest):
    if req.operation == "reverse":
        result = req.text[::-1]
    elif req.operation == "uppercase":
        result = req.text.upper()
    else:
        # This branch is technically unreachable because Pydantic validates the enum,
        # but we keep it for explicit contract compliance.
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported operation: {req.operation}. Supported: reverse, uppercase",
        )
    return {"result": result}