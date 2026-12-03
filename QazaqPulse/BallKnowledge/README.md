# Ball Knowledge (Roblox / Luau)

Футбольная игра-викторина формата «угадай как можно более редкий правильный ответ» для русскоязычного комьюнити.  
3D-сцена в `Workspace` и `Camera` не затрагиваются — реализованы серверная логика, гибридная редкость с `DataStoreService`, умный матчинг опечаток и переводов, интерфейс в `StarterGui`, пузыри над головами персонажей и процедурный звук.

---

## Структура проекта

```text
BallKnowledge/
├── default.project.json                 # Карта синхронизации Rojo
├── README.md
└── src/
    ├── shared/                          # → ReplicatedStorage/BallKnowledge
    │   ├── Config.lua                   # Таймер 25 с, веса 70/30, лимиты
    │   ├── Tiers.lua                    # 8 тиров редкости и некруглые очки
    │   ├── AnswerMatcher.lua            # ё→е, Левенштейн, переводы, транслит
    │   └── UI/
    │       ├── Theme.lua                # Палитра, Montserrat, параметры пружин
    │       ├── Spring.lua               # Физика пружин (response + damping)
    │       ├── Create.lua               # Конструктор инстансов
    │       ├── SoundConfig.lua          # Сэмплы и звуковые cues
    │       ├── Sound.lua                # Звуковой движок + mute
    │       └── Components.lua           # Карточки, кнопки, тир-плашки, fader
    ├── serverStorage/                   # → ServerStorage/BallKnowledge
    │   ├── QuestionsModule.lua          # База вопросов (включая разминку)
    │   └── RarityService.lua            # 70% база + 30% DataStore + clamp
    ├── server/                          # → ServerScriptService/BallKnowledge
    │   └── GameManager.server.lua       # Цикл матча, фильтрация чата, подсчёт
    └── gui/                             # → StarterGui/BallKnowledgeUI
        ├── init.meta.json               # Настройки ScreenGui
        ├── Hud.lua                      # Затемнение, верхняя плашка, тосты, звук
        ├── IntroView.lua                # Карточка вопроса перед стартом
        ├── AnswerView.lua               # Ввод ответа + «Вы имели в виду?»
        ├── RevealView.lua               # Поочерёдное вскрытие с подсчётом очков
        ├── LeaderboardView.lua          # Таблица лидеров и финал матча
        ├── SpeechBubbles.lua            # BillboardGui над головами игроков
        └── BallKnowledgeClient.client.lua
```

---

## Подключение в Roblox Studio

### Вариант 1: Через Rojo (рекомендуется)
1. Установите Rojo (`aftman` / `rokit` или расширение Rojo для VS Code + плагин в Roblox Studio).
2. В терминале перейдите в папку `BallKnowledge` и запустите:
   ```bash
   rojo serve
   ```
3. В Roblox Studio откройте ваш плейс (с готовой 3D-сценой и камерой) и нажмите **Connect** в плагине Rojo.

### Вариант 2: Вручную без Rojo
Создайте в Roblox Studio следующие папки и перенесите скрипты по типам:
1. **`ReplicatedStorage/BallKnowledge`** (`Folder`):
   - `Config`, `Tiers`, `AnswerMatcher` — `ModuleScript`
   - Вложенная `Folder` **`UI`**: `Theme`, `Spring`, `Create`, `SoundConfig`, `Sound`, `Components` — `ModuleScript`
2. **`ServerStorage/BallKnowledge`** (`Folder`):
   - `QuestionsModule`, `RarityService` — `ModuleScript`
3. **`ServerScriptService/BallKnowledge`** (`Folder`):
   - `GameManager` — `Script` (из `GameManager.server.lua`)
4. **`StarterGui/BallKnowledgeUI`** (`ScreenGui`, `ResetOnSpawn = false`, `IgnoreGuiInset = true`, `ZIndexBehavior = Sibling`, `DisplayOrder = 10`):
   - `Hud`, `IntroView`, `AnswerView`, `RevealView`, `LeaderboardView`, `SpeechBubbles` — `ModuleScript`
   - `BallKnowledgeClient` — `LocalScript` (из `BallKnowledgeClient.client.lua`)

---

## Настройка DataStore и тест в Studio

1. **Включите доступ к API в Studio** (для глобальной статистики редкости):
   `Game Settings → Security → Enable Studio Access to API Services → On`.  
   Если флаг выключен, игра не упадёт: `RarityService` выведет одно предупреждение и продолжит работать на локальном кеше сервера.
2. **Быстрый тест разминочного вопроса («Кот / Собака / Горный козёл»):**
   В [Config.lua](src/shared/Config.lua) временно поставьте `WARMUP_FIRST = true`, запустите **Play** (или **Test → Local Server** на 2–3 игрока) и проверьте:
   - ввод `"Grny Kozel"` или `"Mountain goat"` → плашка **«Вы имели в виду: Горный козёл?»** с кнопками **«Да» / «Нет»**;
   - таймер `25` секунд: пропуск даёт `0` очков, любой отправленный ответ — больше `0`;
   - поочерёдное вскрытие ответов, звуковые акценты 8 тиров и пузыри над головами.

---

## Кастомизация

- **Добавить вопросы:** редактируйте [QuestionsModule.lua](src/serverStorage/QuestionsModule.lua). Внутри одной группы `G(tier, { ... })` все ответы имеют одинаковый вес и дают одинаковое число очков.
- **Свои звуки:** замените `Samples` в [SoundConfig.lua](src/shared/UI/SoundConfig.lua) на ваши `rbxassetid://<ID>`. По умолчанию используются встроенные сэмплы клиента Roblox (`rbxasset://`), поэтому звук работает сразу без загрузки ассетов.
