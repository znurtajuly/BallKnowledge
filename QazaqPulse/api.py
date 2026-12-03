import json
import urllib.parse
import urllib.request
from fastapi import FastAPI
from pydantic import BaseModel

app = FastAPI(title="Ball Knowledge API", version="1.0")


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


@app.post("/api/validate-answer")
def validate_answer(req: ValidateRequest):
    """Проверяет неизвестный ответ через поиск в русской Википедии."""
    query = req.answer.strip()
    if len(query) < 2:
        return {"valid": False, "canonical": query, "tier": 1}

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
