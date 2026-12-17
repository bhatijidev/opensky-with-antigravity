import os
import tempfile
from fastapi import FastAPI, File, Form, UploadFile
from faster_whisper import WhisperModel
import uvicorn

app = FastAPI()
_model = None


def get_model():
    global _model
    if _model is None:
        _model = WhisperModel(
            "base",
            device="cpu",
            compute_type="int8",
            cpu_threads=max(4, os.cpu_count() or 4),
        )
    return _model


@app.on_event("startup")
def preload_model():
    get_model()


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/inference")
async def inference(
    file: UploadFile = File(...),
    language: str = Form(default=""),
    prompt: str = Form(default=""),
    response_format: str = Form(default="json"),
):
    suffix = os.path.splitext(file.filename or "audio.wav")[1] or ".wav"
    with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
        tmp.write(await file.read())
        tmp_path = tmp.name
    try:
        model = get_model()
        kwargs = {
            "beam_size": 1,
            "best_of": 1,
            "temperature": 0.0,
            "without_timestamps": True,
            "condition_on_previous_text": False,
        }
        if language and language != "auto":
            kwargs["language"] = language
        if prompt:
            kwargs["initial_prompt"] = prompt
        segments, _ = model.transcribe(tmp_path, **kwargs)
        text = " ".join(seg.text.strip() for seg in segments).strip()
        return {"text": text}
    finally:
        try:
            os.remove(tmp_path)
        except OSError:
            pass


if __name__ == "__main__":
    uvicorn.run(app, host="127.0.0.1", port=8178, log_level="warning")
