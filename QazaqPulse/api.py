import json
import os
import urllib.parse
import urllib.request
from fastapi import FastAPI
from pydantic import BaseModel

app = FastAPI(title="Ball Knowledge API", version="1.1")


class ValidateRequest(BaseModel):
    questionId: str
    prompt: str
    category: str
    answer: str


@app.get("/api/questions")
def get_questions():
    """Отдаёт дополнительные вопросы в формате QuestionsModule."""
    return [
        {
            "id": "remote_memes",
            "category": "Интернет",
            "prompt": "Назови известный мем или тренд в СНГ",
            "hint": "Загружено с сервера",
            "strict": False,
            "groups": [
                {"tier": 1, "answers": [["Шрек", "Shrek"], ["Кот", "Коты", "Cat"]]},
                {"tier": 3, "answers": [["Капибара", "Capybara"], ["Сигма", "Sigma"]]},
                {"tier": 5, "answers": [["Скуф", "Skuf"], ["Чиназес", "Chinazes"]]},
                {"tier": 7, "answers": [["Превед", "Превед медвед", "Preved"]]},
                {"tier": 8, "answers": [["Упячка", "Upyachka"]]},
            ],
        }
    ]


def validate_with_gemini(req: ValidateRequest, api_key: str):
    prompt_text = (
        f"Ты судья в викторине. Категория: '{req.category}'. Вопрос: '{req.prompt}'. "
        f"Ответ игрока: '{req.answer}'. "
        "Ответь строго JSON без markdown: "
        '{"valid": true/false, "canonical": "краткое правильное название на русском", "tier": число от 3 до 8}. '
        "valid=true только если ответ реально подходит по смыслу к вопросу (не случайное слово и не бред). "
        "tier: 3-4 для обычного подходящего ответа, 5-6 для редкого, 7-8 для очень неожиданного, но точного."
    )
    url = (
        "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key="
        + urllib.parse.quote(api_key)
    )
    body = json.dumps({
        "contents": [{"parts": [{"text": prompt_text}]}],
        "generationConfig": {
            "temperature": 0.1,
            "responseMimeType": "application/json",
        },
    }).encode("utf-8")

    request = urllib.request.Request(
        url,
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(request, timeout=3.5) as resp:
        data = json.loads(resp.read().decode("utf-8"))

    text = data["candidates"][0]["content"]["parts"][0]["text"]
    parsed = json.loads(text)
    valid = bool(parsed.get("valid", False))
    canonical = str(parsed.get("canonical") or req.answer.strip())
    tier = int(parsed.get("tier") or (4 if valid else 1))
    tier = max(1, min(8, tier))
    return {"valid": valid, "canonical": canonical, "tier": tier}


@app.post("/api/validate-answer")
def validate_answer(req: ValidateRequest):
    """Проверяет неизвестный ответ через Gemini AI (если задан GEMINI_API_KEY) или Википедию."""
    query = req.answer.strip()
    if len(query) < 2:
        return {"valid": False, "canonical": query, "tier": 1}

    gemini_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if gemini_key:
        try:
            return validate_with_gemini(req, gemini_key)
        except Exception:
            pass

    url = (
        "https://ru.wikipedia.org/w/api.php?action=query&list=search&srlimit=1&format=json&srsearch="
        + urllib.parse.quote(query)
    )
    try:
        request = urllib.request.Request(url, headers={"User-Agent": "BallKnowledgeBot/1.0"})
        with urllib.request.urlopen(request, timeout=3.5) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        hits = data.get("query", {}).get("search", [])
        if hits:
            title = hits[0].get("title", query)
            return {"valid": True, "canonical": title, "tier": 4}
        return {"valid": False, "canonical": query, "tier": 1}
    except Exception:
        return {"valid": True, "canonical": query, "tier": 3}
