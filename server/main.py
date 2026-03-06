from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

app = FastAPI()


class HealthResponse(BaseModel):
    status: str


class AnalyzeRequest(BaseModel):
    text: str


class AnalyzeResponse(BaseModel):
    word_count: int
    char_count: int
    sentence_count: int


class TransformRequest(BaseModel):
    text: str
    operation: str  # must be a plain string, not an enum or Literal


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
    op = req.operation
    if op == "reverse":
        result = req.text[::-1]
    elif op == "uppercase":
        result = req.text.upper()
    else:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported operation: {op}. Supported: reverse, uppercase",
        )
    return {"result": result}