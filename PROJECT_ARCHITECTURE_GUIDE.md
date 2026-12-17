# Подробное руководство по архитектуре и разработке проекта (CommonCore R7.0)

Этот документ описывает полную архитектуру проекта в `C:/Users/PCWS/Desktop/commoncore-master`, взаимодействие всех подсистем и пошаговые инструкции по созданию контента, механик, сцен, NPC, предметов, квестов, диалогов и UI.

---

## Содержание

1. [Общая характеристика и текущая конфигурация проекта](#1-общая-характеристика-и-текущая-конфигурация-проекта)
2. [Структура директорий и правила организации файлов](#2-структура-директорий-и-правила-организации-файлов)
3. [Жизненный цикл запуска, модулей и сцен](#3-жизненный-цикл-запуска-модулей-и-сцен)
4. [Система модулей (`CCModule` и `CCAsyncModule`)](#4-система-модулей-ccmodule-и-ccasyncmodule)
5. [Система состояний и сохранений (`GameState`, `MetaState`, `PersistState`, `ConfigState`)](#5-система-состояний-и-сохранений)
6. [Управление ресурсами (`ResourceManager` и `CoreUtils.LoadResource`)](#6-управление-ресурсами-resourcemanager)
7. [Коммуникация, скриптинг, ввод, пауза, аудио и строки](#7-коммуникация-скриптинг-ввод-пауза-аудио-и-строки)
8. [Мир, сущности и система взаимодействий (`CommonCoreModules/World`)](#8-мир-сущности-и-система-взаимодействий-world)
9. [RPG-подсистемы (`CommonCoreGame/RPGGame`)](#9-rpg-подсистемы-rpggame)
10. [UI, HUD, внутриигровое меню (IGUI) и темизация](#10-ui-hud-внутриигровое-меню-igui-и-темизация)
11. [Пошаговые рецепты разработки (How-To Cookbook)](#11-пошаговые-рецепты-разработки-how-to-cookbook)
12. [Важные нюансы и частые ошибки (Pitfalls)](#12-важные-нюансы-и-частые-ошибки-pitfalls)

---

## 1. Общая характеристика и текущая конфигурация проекта

- **Фреймворк:** **CommonCore R7.0** (модульный RPG / FPS-RPG фреймворк для Unity).
- **Версия Unity:** `6000.5.10f1` (активный рендер-пайплайн: **Built-in Render Pipeline**, при этом в `Packages/manifest.json` также установлены пакеты URP, HDRP, ShaderGraph, Terrain Tools, AI Navigation, PostProcessing v2, Newtonsoft.Json и Unity MCP).
- **Стартовая игровая сцена (`CoreParams.InitialScene`):** `Village` (`Assets/Scenes/World/Village.unity`, `buildIndex = 12`).
- **Текущие особенности сцены `Village`:**
  - `WorldRoot` с `WorldSceneController`: `PlayerPrefabOverride = "spec_player_village"`, `HudOverride = "DefaultHUD"`, `AllowQuicksave = true`, `AutoRestore = true`, `AutoCommit = true`.
  - Префаб игрока `Assets/Resources/Entities/spec_player_village.prefab` — вариант без `PlayerWeaponComponent` и `PlayerShieldComponent`, с пользовательским прицелом `CenterAsterisk` (`Assets/scipts/deepseek_csharp_20261211_5e04d6.cs`) на `CameraRoot` и анимированной моделью **`Survivalist_Model`** (вложенный префаб `Survivalist (4)` с контроллером `Assets/TerrainLayers/Winter/Player/SurvivalistPlayer.controller`). Переключение между 1-м и 3-м лицом — клавиша **`V`** (`ChangeView`).
  - Ландшафт `WorldRoot/Terrain` (`Assets/New Terrain 1.asset`) оформлен как неровная зимняя поляна со слоями и зимними хвойными/берёзовыми деревьями в `Assets/TerrainLayers/Winter/`.

### Карта сцен в Build Settings

| Index | Сцена | Назначение |
|---:|---|---|
| 0 | `Assets/CommonCore/Scenes/InitScene.unity` | Точка инициализации всех модулей CommonCore |
| 1 | `Assets/CommonCore/Scenes/FakeExitScene.unity` | Служебная сцена выхода (для WebGL и т.п.) |
| 2 | `Assets/CommonCore/Scenes/MainMenuScene.unity` | Главное меню |
| 3 | `Assets/CommonCore/Scenes/LoadingScene.unity` | Промежуточная сцена переходов, загрузки сейвов и `NewGame`/`EndGame` |
| 4 | `Assets/CommonCore/Scenes/GameOverScene.unity` | Экран поражения |
| 5 | `Assets/CommonCore/Scenes/ExampleScene.unity` | Пример базовой сцены |
| 6–11 | `Assets/Scenes/Other/*TestScene.unity` | Тестовые полигоны (`TestScene`, `ForestTestScene`, `UITestScene`, `LosTestScene`, `NavigationNodeTestScene`, `VideoTestScene`) |
| 12 | `Assets/Scenes/World/Village.unity` | Основная рабочая игровая сцена |

---

## 2. Структура директорий и правила организации файлов

Проект чётко разделён на **три архитектурных слоя** + **данные/ресурсы**:

```text
Assets/
├── CommonCore/                  # [СЛОЙ 1: ЯДРО — старайтесь не ломать без необходимости]
│   ├── Core/                    # 115 .cs: CCBase, CCModule, CoreParams, ResourceManager,
│   │                            #          QDMS, Scripting, Config, Audio, Input, LockPause,
│   │                            #          StringSub, UI, Video, Async, AddonSupport, Migrations, PxEnum
│   ├── CoreShared/              # 48 .cs: BaseSceneController, GameStateBase, MetaStateBase,
│   │                            #         PersistStateBase, SaveUtils, SharedUtils, базовые меню/HUD
│   ├── Editor/                  # Build hooks (PreBuildGenerateResourceManifest, PxEnumDrawer)
│   ├── Resources/Core/          # Ресурсы ядра (DefaultHUD, Modals, IGUI_Menu, Themes, BaseStrings)
│   └── Scenes/                  # Системные сцены (Init, MainMenu, Loading, GameOver)
│
├── CommonCoreModules/           # [СЛОЙ 2: ПОДКЛЮЧАЕМЫЕ МОДУЛИ]
│   ├── World/                   # 83 .cs: WorldSceneController, BaseController, ThingController,
│   │                            #         ActionTrigger/ActionSpecial, Interactable, Restorable,
│   │                            #         FacingSprites, Hitbox, WorldUtils, PlayerFlags
│   ├── ExplicitKBMInput/        # Реализация ввода с клавиатуры/мыши с переназначением клавиш
│   ├── BasicConsole/            # Встроенная консоль команд
│   ├── AddonSupport/            # Загрузка модов/аддонов
│   ├── Campaign/                # Утилиты кампании
│   └── UnityPostProcessingV2Integration/
│
├── CommonCoreGame/              # [СЛОЙ 3: ИГРОВОЙ RPG-СЛОЙ — основное место для геймплейного кода]
│   ├── RPGGame/                 # 102 .cs: RpgModule, GameParams, DifficultyValues,
│   │   ├── RPG/                 #   CharacterModel, InventoryModel, QuestModel, Factions, Containers, RpgValues
│   │   ├── World/               #   PlayerController + компоненты, ActorController + компоненты, ItemController, ContainerController
│   │   ├── Dialogue/            #   DialogueModule, DialogueController, DialogueInitiator, Monologue, VNX
│   │   ├── Conditional/         #   Условия, микроскрипты, DelayedEvents
│   │   ├── ObjectActions/       #   RPG-триггеры и экшены (InitiateDialogueSpecial, MicroscriptSpecial, QuestStageTrigger...)
│   │   ├── State/               #   GameState.cs (partial — СЮДА ДОБАВЛЯТЬ СВОИ ПОЛЯ СОХРАНЕНИЯ!)
│   │   └── UI/                  #   RpgHUDController, Inventory/Character/Journal/Map/Container/LevelUp UI
│   └── Resources/Game/          # UI и префабы RPG-слоя (DefaultWorldHUD, DialogueSystem, IGUI_Menu...)
│
├── Resources/                   # [ВАШИ ИГРОВЫЕ ДАННЫЕ И ПРЕФАБЫ — высший приоритет загрузки!]
│   ├── Data/
│   │   ├── Items/               # JSON-описания предметов (по файлу на предмет или группу)
│   │   ├── Quests/              # JSON-описания квестов
│   │   ├── Dialogue/            # JSON-графы диалогов
│   │   ├── Monologue/           # JSON-реплики NPC (короткие фразы)
│   │   ├── RPGDefs/             # init_player.json, init_containers.json, factions.json, difficulty.json, rpg_quests.json
│   │   └── Strings/             # Таблицы строк/локализации (BaseStrings.json и др.)
│   ├── Entities/                # Префабы сущностей (spec_player*, npc_*, prop_*, spec_item, wm_*)
│   ├── Effects/                 # Префабы эффектов, снарядов и хит-паффов (Bullet, DefaultHitPuff...)
│   ├── WeaponViewModels/        # ViewModel-префабы оружия от первого лица
│   ├── DynamicSound/            # Звуковые эффекты (AudioPlayer.PlaySound)
│   ├── DynamicMusic/            # Музыкальные треки (AudioPlayer.SetMusic)
│   ├── DynamicTexture/          # Динамические текстуры
│   ├── Dialogue/                # Портреты (char/) и фоны (bg/) диалогов
│   └── UI/                      # Иконки (Icons/), карты (Maps/), портреты (Portraits/), кастомные панели
│
├── Scenes/                      # Игровые сцены проекта (World/Village.unity и тестовые сцены)
├── Survivalist/                 # Ассет персонажа Military Survivalist (модели, скины, Built-in/URP/HDRP маты, Humanoid-анимации)
├── Kevin Iglesias/              # Дополнительные Humanoid-анимации (работа, сбор, рыбалка, фермерство, idle)
├── TerrainLayers/               # Настроенные слои ландшафта, зимние текстуры, шейдеры, деревья и SurvivalistPlayer.controller
├── Shared/Scripts/              # Общие/экспериментальные скрипты и примеры (TestScripts.cs и др.)
└── scipts/                      # Пользовательские скрипты (CenterAsterisk.cs)
```

> **Золотое правило редактирования:**
> - **НЕ редактируйте** `GameStateBase.cs`, `MetaStateBase.cs`, `PersistStateBase.cs` (в них прямо указано `//DO NOT EDIT THIS FILE`).
> - **Редактируйте/расширяйте:** `Assets/CommonCoreGame/RPGGame/State/GameState.cs` (`partial class GameState`), `Assets/CommonCore/Core/CoreParams.cs`, `Assets/CommonCoreGame/RPGGame/GameParams.cs`, а новые игровые скрипты складывайте в отдельную папку (например, `Assets/Game/Scripts/` или `Assets/CommonCoreGame/`).

---

## 3. Жизненный цикл запуска, модулей и сцен

### 3.1. Инициализация CommonCore (`CCBase`)

CommonCore запускается автоматически через `[RuntimeInitializeOnLoadMethod]` в `Assets/CommonCore/Core/CCBase.cs`:

1. `CoreParams.EditorStartupPolicy` и `PlayerStartupPolicy` установлены в `StartupPolicy.Asynchronous`.
2. Если в редакторе нажать **Play** в любой сцене кроме `InitScene` (например, прямо в `Village.unity`), `CCBase.OnApplicationStartLate()`:
   - запоминает текущую сцену в `LoadSceneAfterInit = currentScene.name`;
   - переходит на `InitScene`;
   - асинхронно запускает `CCBase.StartupAsync()`;
   - после инициализации всех модулей автоматически возвращается в `Village`.
3. Порядок шагов внутри `StartupAsync()`:
   1. `DoInitialSetup()` — загрузка `CoreParams`, сбор типов (`BaseGameTypes`), настройка `PxEnum`, `MigrationsManager`, создание `CCMonoBehaviourHook` (`DontDestroyOnLoad`).
   2. Загрузка **Explicit-модулей** в строгом порядке (`CoreParams.ExplicitModules`):
      `QdmsMessageBus` → `ConfigModule` → `DebugModule` → `AsyncModule` → `ScriptingModule` → `ConsoleModule`.
   3. `InitializeResourceManager()` — инициализация `ResourceManager` и чтение `ResourceManifest`.
   4. Загрузка остальных `CCModule` по приоритету: **`[CCEarlyModule]`** → **обычные модули** → **`[CCLateModule]`**.
   5. Вызов `OnAllModulesLoaded()` у всех модулей → вызов хука `ScriptHook.AfterModulesLoaded`.
   6. Загрузка аддонов и `StreamingAssets` через `AddonManager` → `OnAllAddonsLoaded()` → `ScriptHook.AfterAddonsLoaded`.
   7. `CCBase.Initialized = true`, затем `InitScene` переводит игру в `LoadSceneAfterInit` (`MainMenuScene` в билде или открытую сцену в редакторе).

### 3.2. Поток сцен и `LoadingScene`

Все переходы между сценами в CommonCore идут через `SharedUtils` и промежуточную `LoadingScene`:

```mermaid
flowchart LR
    Init["InitScene (CCBase.StartupAsync)"] --> MainMenu["MainMenuScene"]
    MainMenu -->|"SharedUtils.StartGame()"| Loading["LoadingScene"]
    Loading -->|"NewGame -> GameState.LoadInitial()"| World["World Scene (Village)"]
    World -->|"SharedUtils.ChangeScene(next)"| Loading
    Loading -->|"ChangeScene"| World2["Next World Scene"]
    World -->|"SharedUtils.LoadGame(save)"| Loading
    Loading -->|"LoadGame -> Deserialize"| World
    World -->|"PlayerDead / ShowGameOver()"| GameOver["GameOverScene"]
    World -->|"SharedUtils.EndGame()"| Loading
    Loading -->|"EndGame"| MainMenu
```

**Важно:** никогда не переключайте игровые сцены голым `SceneManager.LoadScene(...)` во время геймплея — используйте `SharedUtils.ChangeScene("SceneName")`, иначе не выполнятся `Commit()`, автосохранение, `Intents` и перенос игрока!

### 3.3. Жизненный цикл игровой сцены (`WorldSceneController`)

Каждая игровая сцена мира обязана иметь корневой объект **`WorldRoot`** с компонентом `WorldSceneController` (наследник `BaseSceneController`).

Порядок выполнения при входе в сцену:
1. **`Awake()`**
   - Подписывается на `QdmsMessageBus` (`HandleMessage`).
   - Устанавливает `BaseSceneController.Current = this`.
   - `InitUI()` — создаёт `UI/IGUI_Menu` (внутриигровое меню) и `UI/DefaultEventSystem` внутри `UIRoot`.
   - `InitHUD()` — создаёт `UI/{HudOverride ?? DefaultWorldHUD}` внутри `UIRoot`.
   - Если `GameState` ещё не создан (прямой запуск из редактора), вызывает `GameState.LoadInitial()` и `CCBase.OnGameStart()`.
   - Регистрирует `TempPlayerFlags` в `GameState.Instance.PlayerFlags`.
2. **`Start()`**
   - Записывает `GameState.Instance.CurrentScene`.
   - Если `AutoRestore == true`:
     1. `MetaState.Instance.IntentsExecutePreload()` (например, подготовка точки спавна `PlayerSpawnIntent`).
     2. `Restore()`:
        - Восстанавливает `LocalStore` сцены;
        - Хук `ScriptHook.BeforeWorldRestore`;
        - `ActivateEntityPlaceholders()` — заменяет все `EntityPlaceholder` на реальные префабы сущностей;
        - `RestoreLocalObjects()` — восстанавливает состояние всех `LocalRestorableComponent` сцены;
        - `RestoreMotileObjects()` — восстанавливает переносимые между сценами объекты (`MotileRestorableComponent`);
        - `RestorePlayer()` — спавнит или восстанавливает игрока (`PlayerPrefabOverride` или `spec_player`) в `PlayerSpawnPoint` / сохранённой позиции;
        - Хук `ScriptHook.AfterWorldRestore`.
     3. `MetaState.Instance.IntentsExecutePostload()`.
   - Запускает фоновую музыку (`SetMusic`), если указана.
   - Вызывает `ScriptHook.AfterSceneLoad`.
   - Если `AutosaveOnEnter == true` и это не загрузка сейва — делает автосохранение.
3. **Выход из сцены (`ExitScene()`):**
   - `Commit()` — обходит все `RestorableComponent` **внутри `WorldRoot`** (дочерние объекты!), сохраняет их в `GameState.LocalObjectState[sceneName]`, `MotileObjectState`, `PlayerWorldState`, сохраняет `LocalStore`.
   - Если `AutosaveOnExit == true` — делает автосохранение.

---

## 4. Система модулей (`CCModule` и `CCAsyncModule`)

CommonCore автоматически обнаруживает через рефлексию все неабстрактные наследники `CCModule` и создаёт их по одному экземпляру при запуске.

### Загружаемые модули проекта

| Порядок | Модуль | Назначение |
|---|---|---|
| Explicit | `QdmsMessageBus` | Шина broadcast-сообщений |
| Explicit | `ConfigModule` | Загрузка/сохранение `ConfigState` и вкладки меню настроек |
| Explicit | `DebugModule` | Расширенное логирование (`CDebug`) и FPS-счётчик |
| Explicit | `AsyncModule` | Интеграция `async`/`await` и корутин |
| Explicit | `ScriptingModule` | Регистрация и вызов `[CCScript]` / `[CCScriptHook]` |
| Explicit | `ConsoleModule` | Консоль разработчика и команды `[Command]` |
| Early | `StateModule` | Управление `GameState`, `MetaState`, `PersistState`, игровым временем |
| Early | `UIModule` | Регистрация панелей IGUI-меню и движок тем (`UIThemeAsset`) |
| Normal | `AudioModule` | Управление `AudioPlayer`, динамическими звуками и музыкой |
| Normal | `InputModule` | Абстракция `MappedInput` и выбор маппера (`ExplicitKBMInput`) |
| Normal | `LockPauseModule` | Стек блокировок ввода и паузы игры |
| Normal | `StringSubModule` | Локализация, подстановки и макросы (`Sub.Replace`, `Sub.Macro`) |
| Normal | `VideoModule` | Воспроизведение видео |
| Normal | `GameDataModule` | Загрузка произвольных JSON-таблиц |
| Normal | `RpgModule` | Загрузка `GameParams`, `DifficultyValues`, `FactionModel`, `InventoryModel`, `QuestModel`, `RpgValues` |
| Normal | `DialogueModule` | Загрузка всех диалогов (`Data/Dialogue/`) и монологов (`Data/Monologue/`) |
| Normal | `AddonSupportModule` | Поддержка внешних аддонов |

### Как создать свой модуль

```csharp
using CommonCore;

namespace MyGame
{
    // Можно добавить [CCEarlyModule] или [CCLateModule]
    public class WeatherModule : CCModule
    {
        public static WeatherModule Instance { get; private set; }

        public WeatherModule()
        {
            Instance = this;
            Log("WeatherModule initialized");
        }

        public override void OnAllModulesLoaded() { /* доступ к другим модулям безопасен здесь */ }
        public override void OnGameStart() { /* старт новой игры или загрузки */ }
        public override void OnSceneLoaded() { /* после загрузки каждой сцены */ }
        public override void OnFrameUpdate() { /* вызывается каждый кадр через CCMonoBehaviourHook */ }
        public override void OnSceneUnloaded() { }
        public override void OnGameEnd() { }
        public override void Dispose() { Instance = null; }
    }
}
```

Получение модуля из любого места: `var ui = CCBase.GetModule<UIModule>();` (или через `Instance`, если модуль его предоставляет).

---

## 5. Система состояний и сохранений

В CommonCore существуют **4 отдельных объекта состояния** с разным временем жизни:

| Класс | Время жизни | Сохраняется на диск? | Что хранит |
|---|---|---|---|
| **`GameState.Instance`** | Одно прохождение / кампания | Да (в файл сейва `.json`) | Флаги кампании (`CampaignFlags`), переменные (`CampaignVars`), квесты (`QuestState`), персонаж игрока (`PlayerRpgState`), фракции (`FactionState`), контейнеры (`ContainerState`), состояние объектов сцен (`LocalObjectState`, `LocalDataState`), время мира (`WorldTimeState`), отложенные события (`DelayedEvents`), `PlayerFlags` |
| **`MetaState.Instance`** | Текущая сессия запуска (живёт между сценами) | Нет | Данные перехода (`NextScene`, `PreviousScene`, `TransitionType`, `LoadSave`), одноразовые `Intents` (например, `PlayerSpawnIntent`), `SessionFlags` |
| **`PersistState.Instance`** | Постоянно между всеми кампаниями | Да (`persist.json`) | Прогресс профиля, ачивки, последний `LastCampaignIdentifier`, глобальные флаги |
| **`ConfigState.Instance`** | Настройки пользователя | Да (`config.json`) | Графика, громкость, клавиши, сложность (`Difficulty`), флаг `UseVerboseLogging`, `QuicksaveKey`/`QuickloadKey` |

### Как добавить свои сохраняемые данные в `GameState`

Редактируйте **`Assets/CommonCoreGame/RPGGame/State/GameState.cs`** (это `partial class GameState`) или создайте свой файл с `partial class GameState` в пространстве имён `CommonCore.State`:

```csharp
using CommonCore.State;
using System.Collections.Generic;

namespace CommonCore.State
{
    public partial class GameState
    {
        // Автоматически сериализуется в JSON-сейв через Newtonsoft.Json!
        public float PlayerBodyTemperature { get; set; } = 36.6f;
        public HashSet<string> DiscoveredCampfires { get; private set; } = new HashSet<string>();

        [Init] // Вызывается при старте новой игры (GameState.LoadInitial)
        private void InitSurvivalState()
        {
            PlayerBodyTemperature = 36.6f;
        }

        [AfterLoad] // Вызывается сразу после загрузки сейва (десериализации)
        private void AfterLoadSurvivalState()
        {
            // Переподключение runtime-подписок, если нужно
        }
    }
}
```

### Флаги, переменные и квесты в `GameState`

```csharp
var gs = GameState.Instance;

// Флаги кампании (bool, без учёта регистра в большинстве мест, лучше соблюдать единый регистр)
gs.CampaignFlags.Add("MetElder");
bool met = gs.CampaignFlags.Contains("MetElder");

// Переменные кампании (Dictionary<string, object>)
gs.CampaignVars["VillageReputation"] = 10;
int rep = gs.CampaignVars.GetOrDefault("VillageReputation", 0);

// Квесты (Dictionary<string, int>): 0 = не начат, >0 = активная стадия, <0 = завершён/провален
gs.StartQuest("WinterHunt", 10);
gs.SetQuestStage("WinterHunt", 20);
gs.EndQuest("WinterHunt", -1);
int stage = gs.GetQuestStage("WinterHunt");

// Флаги состояния игрока (заменяют устаревшие PlayerInControl / AttackEnabled!)
gs.PlayerFlags.Add(PlayerFlags.NoAttack);      // запретить атаку
gs.PlayerFlags.Add(PlayerFlags.NoMove);        // запретить движение
gs.PlayerFlags.Add(PlayerFlags.NoInteract);    // запретить взаимодействие
gs.PlayerFlags.Add(PlayerFlags.Frozen);        // полностью заморозить
gs.PlayerFlags.Add(PlayerFlags.Immortal);      // бессмертие
gs.PlayerFlags.Add(PlayerFlags.NoTarget);      // враги не видят игрока
// Для временных флагов только на текущую сцену используйте:
// ((WorldSceneController)BaseSceneController.Current).TempPlayerFlags.Add(PlayerFlags.NoAttack);
```

### Сохранение объектов сцены (`RestorableComponent`)

Чтобы объект в сцене сохранял позицию, активность, здоровье, инвентарь или кастомные поля при переходе между сценами и в сейвах:
1. Объект **обязательно должен быть дочерним объектом `WorldRoot`**.
2. Его `gameObject.name` (это его **TID — Thing ID**) должен быть **уникальным в пределах сцены**!
3. На объекте должен быть один из компонентов:
   - `LocalRestorableComponent` — сохраняется в рамках текущей сцены (NPC, сундуки, предметы, двери, разрушаемые объекты).
   - `MotileRestorableComponent` — переносится между сценами (например, компаньон).
   - `PlayerRestorableComponent` — стоит на префабе игрока.
4. Для сохранения своих полей на любом дочернем компоненте реализуйте интерфейс `IHaveRestorableExtraData`:
   - `void CommitExtraData(IDictionary<string, object> data)`
   - `void RestoreExtraData(IDictionary<string, object> data)`

---

## 6. Управление ресурсами (`ResourceManager`)

CommonCore использует собственный `ResourceManager` поверх `UnityEngine.Resources` с **слоями переопределения (приоритет от высшего к низшему)**:

1. Внешние аддоны (`Addons/`) и `StreamingAssets/elocal` (если включены).
2. **`Assets/Resources/<path>`** — ваши ресурсы проекта (высший приоритет среди встроенных!).
3. **`Assets/CommonCoreGame/Resources/Game/<path>`** — ресурсы RPG-слоя.
4. **`Assets/CommonCore/Resources/Core/<path>`** — ресурсы ядра.

### Правила загрузки ресурсов

```csharp
// Загрузка одного ресурса (БЕЗ префиксов "Core/" и "Game/" и БЕЗ расширения файла!)
GameObject prefab = CoreUtils.LoadResource<GameObject>("Entities/npc_engineer");
TextAsset json = CoreUtils.LoadResource<TextAsset>("Data/RPGDefs/init_player");
AudioClip clip = CoreUtils.LoadResource<AudioClip>("DynamicSound/DoorSwingOpen");

// Проверка существования
bool exists = CoreUtils.CheckResource<GameObject>("Entities/my_custom_npc");

// Загрузка всех ресурсов в папке (объединяет все слои!)
TextAsset[] itemFiles = CoreUtils.LoadResources<TextAsset>("Data/Items/");
```

> **Удобный паттерн переопределения:** если вы хотите заменить стандартный `IGUI_Menu` или `DefaultWorldHUD` без редактирования `CommonCore/`, просто положите свой префаб с тем же именем в `Assets/Resources/UI/DefaultWorldHUD.prefab` — `ResourceManager` автоматически загрузит ваш файл вместо `CommonCoreGame/Resources/Game/UI/DefaultWorldHUD.prefab`!

---

## 7. Коммуникация, скриптинг, ввод, пауза, аудио и строки

### 7.1. Шина сообщений QDMS (`CommonCore.Messaging`)

Используется для слабой связанности между геймплеем, HUD и контроллерами сцен:

```csharp
using CommonCore.Messaging;

// Отправка простого флага
QdmsMessageBus.Instance.PushBroadcast(new QdmsFlagMessage("PlayerDead"));

// Отправка сообщения с данными
QdmsMessageBus.Instance.PushBroadcast(
    new QdmsKeyValueMessage("HUDPushMessage", "Message", "Вы вошли в зимний лес")
);

// Подписка в MonoBehaviour
private QdmsMessageInterface _msgInterface;

void Awake()
{
    _msgInterface = new QdmsMessageInterface(gameObject);
    _msgInterface.SubscribeReceiver(HandleMessage);
}

private void HandleMessage(QdmsMessage msg)
{
    if (msg is QdmsFlagMessage flag && flag.Flag == "RpgInventoryChanged")
    {
        // обновить UI
    }
}
```

### 7.2. Система скриптов и хуков (`CommonCore.Scripting`)

Позволяет помечать любые статические (или singleton) C#-методы атрибутом `[CCScript]` и вызывать их по имени из JSON-диалогов, микроскриптов, `ScriptExecuteSpecial`, консоли или других скриптов, а также подписываться на системные события через `[CCScriptHook]`:

```csharp
using CommonCore.Scripting;
using UnityEngine;

public static class VillageScripts
{
    // Вызов по имени "Village.Greet" (или "VillageScripts.Greet" если ClassName не указан)
    [CCScript(ClassName = "Village", Name = "Greet")]
    public static void GreetPlayer(ScriptExecutionContext ctx, string npcName)
    {
        Debug.Log($"Привет от {npcName}! Активатор: {ctx.Activator?.name}");
    }

    // Автоматический вызов по событию движка
    [CCScript, CCScriptHook(Hook = ScriptHook.AfterSceneLoad, AllowExplicitCalls = false)]
    private static void OnAnySceneLoaded(ScriptExecutionContext ctx)
    {
        Debug.Log("Сцена загружена: " + UnityEngine.SceneManagement.SceneManager.GetActiveScene().name);
    }
}
```

Вызов из C#:
```csharp
ScriptingModule.Call("Village.Greet", new ScriptExecutionContext { Caller = this }, "Староста");
```

**Основные `ScriptHook`:** `AfterModulesLoaded`, `AfterAddonsLoaded`, `OnGameStart`, `OnGameEnd`, `OnGameLoad`, `OnSceneLoad`, `AfterSceneLoad`, `OnSceneUnload`, `OnPlayerSpawn`, `OnGameOver`, `AfterMainMenuCreate`, `AfterIGUIMenuCreate`, `OnIGUIMenuOpen`, `OnFrameUpdate`, `OnWorldTimeUpdate`, `OnEntitySpawn`, `OnEffectSpawn`, `BeforeSaveSerialize`, `BeforeSaveWrite`, `AfterSaveRead`, `AfterSaveDeserialize`, `BeforeWorldRestore`, `AfterWorldRestore`, `BeforeWorldCommit`, `AfterWorldCommit`.

### 7.3. Ввод (`CommonCore.Input`)

Не используйте напрямую `Input.GetKey` для игровых действий — используйте `MappedInput` и константы `DefaultControls`:

```csharp
using CommonCore.Input;

float moveX = MappedInput.GetAxis(DefaultControls.MoveX);
float moveY = MappedInput.GetAxis(DefaultControls.MoveY);
bool usePressed = MappedInput.GetButtonDown(DefaultControls.Use);
bool fireHeld = MappedInput.GetButton(DefaultControls.Fire);
```

Стандартные контролы (`DefaultControls`):
- Оси: `MoveX` (`Horizontal`), `MoveY` (`Vertical`), `LookX`, `LookY`, `NavigateX`, `NavigateY`.
- Кнопки: `Jump`, `Sprint` (`Run`), `Crouch`, `Fire` (`Fire1`), `AltFire` (`Fire2`), `Zoom` (`Fire3`), `Reload`, `Use`, `AltUse` (`Use2`), `Offhand1`, `Offhand2`, `OpenMenu`, `OpenFastMenu`, `ChangeView`, `Submit`, `Cancel`.
- Свои контролы добавляются в `CoreParams.AdditionalAxes` и `CoreParams.AdditionalButtons`.

### 7.4. Пауза и блокировка ввода (`LockPauseModule`)

**Никогда не ставьте `Time.timeScale = 0` вручную!** Используйте стековую систему `LockPauseModule`, привязывая блокировку к объекту-владельцу (при уничтожении владельца блокировка автоматически снимется):

```csharp
using CommonCore.LockPause;

// Поставить игру на паузу (например, при открытии UI или диалога)
LockPauseModule.PauseGame(PauseLockType.AllowMenu, this);
LockPauseModule.LockControls(InputLockType.GameOnly, this);

// Снять паузу/блокировку
LockPauseModule.UnpauseGame(this);
LockPauseModule.UnlockControls(this);

// Проверка состояния в Update() своих скриптов:
if (LockPauseModule.IsPaused() || LockPauseModule.IsInputLocked()) return;
```

### 7.5. Аудио (`AudioPlayer`)

- Звуки лежат в `Assets/Resources/DynamicSound/`.
- Музыка лежит в `Assets/Resources/DynamicMusic/`.

```csharp
using CommonCore.Audio;

// 2D-звук
AudioPlayer.Instance.PlaySound("DoorSwingOpen", SoundType.Sound, false);
// 3D-звук в точке мира
AudioPlayer.Instance.PlaySoundPositional("HitWood", SoundType.Sound, false, transform.position);
// Фоновая музыка (слоты: Ambient, Event, User и др.)
AudioPlayer.Instance.SetMusic("winter_wind", MusicSlot.Ambient, 0.8f, true, false);
AudioPlayer.Instance.StartMusic(MusicSlot.Ambient);
```

### 7.6. Строки, макросы и субтитры (`CommonCore.StringSub` / `Subtitle`)

В диалогах, UI и вызовах `Sub.Macro(...)` работают встроенные подстановки:
- `<l:LIST:KEY>` — поиск в JSON-таблице строк (`Data/Strings/*.json`).
- `<player:name>`, `<player:pronoun>` — имя и местоимения игрока.
- `<av:DerivedStats.Skills.SocialLeverage>` — значение стата/навыка игрока.
- `<inv:medkit>` / `<invname:medkit>` — количество / красивое название предмета.
- `<cpf:FlagName>`, `<cpv:VarName>`, `<cqs:QuestName>`, `<cqname:QuestName>`.
- `<s:Class.Method|arg0|arg1>` — вставка результата вызова `[CCScript]`.
- Показать субтитр/уведомление внизу экрана: `Subtitle.Show("Холодный ветер усиливается...", 4f, true);`.

### 7.7. Консоль разработчика (`[Command]`)

Любой статический метод можно сделать консольной командой:
```csharp
using CommonCore.Console;

public static class MyDebugCommands
{
    [Command(alias = "WarmUp", className = "Survival")]
    static void WarmUpPlayer(string amount = "10")
    {
        ConsoleModule.WriteLine("Игрок согрет на " + amount);
    }
}
```

---

## 8. Мир, сущности и система взаимодействий (`World`)

### 8.1. Сущности, FormID (FID) и ThingID (TID)

В CommonCore у каждой сущности мира (наследник `BaseController`) есть два идентификатора:
- **FormID (FID)** — задаётся в поле `EditorFormID` префаба и совпадает с именем префаба в `Assets/Resources/Entities/` (например, `npc_engineer`, `spec_item`, `prop_testtree`). Определяет **тип** объекта.
- **ThingID (TID)** — это **`gameObject.name`** конкретного экземпляра в сцене (например, `VillageElder_01`, `Chest_House1`). Используется для поиска и сохранения состояния!

**Иерархия основных контроллеров:**
- `BaseController` — базовый класс сущности (`FormID`, `Tags`, `HitMaterial`, `CommitEntityData`/`RestoreEntityData`, передача событий `IReceiveEntityEvents` дочерним компонентам).
  - `ThingController` — статический или физический объект мира.
    - `DestroyableThingController` — разрушаемый объект (например, ящик/бочка с HP и `OnDeathSpecial`).
  - `PlayerController` — игрок (`ITakeDamage`, `IAmTargetable`, `IAmPushable`, `IControlPlayerCamera`).
  - `ActorController` — NPC / враг (`ITakeDamage`, `IAmTargetable`, `IAmPushable`).
  - `ItemController` — подбираемый предмет на земле (`spec_item.prefab`).
  - `ContainerController` — сундук / контейнер с лутом.

### 8.2. Утилиты мира (`WorldUtils`)

```csharp
using CommonCore.World;

// Игрок и камера
GameObject playerGo = WorldUtils.GetPlayerObject();
BaseController playerCtrl = WorldUtils.GetPlayerController();
Camera cam = WorldUtils.GetActiveCamera();

// Поиск сущностей в сцене
BaseController npc = WorldUtils.FindEntityByTID("VillageElder_01");
List<BaseController> guards = WorldUtils.FindEntitiesWithFormID("npc_guard");
List<BaseController> tagged = WorldUtils.FindEntitiesWithTag("Interactable");

// Спавн сущности из Assets/Resources/Entities/<formID>.prefab внутри WorldRoot
GameObject spawned = WorldUtils.SpawnEntity("npc_engineer", "Engineer_02", pos, Quaternion.identity, null);

// Спавн эффекта из Assets/Resources/Effects/<effectID>.prefab
WorldUtils.SpawnEffect("DefaultHitPuff", hitPos, Quaternion.identity, null);
```

### 8.3. Система ActionTrigger → ActionSpecial (интеракции без кода)

Вся логика дверей, рычагов, зон-триггеров, диалогов, спавна и переходов между сценами строится на паре **`ActionTrigger`** (или `InteractableComponent`) → **`ActionSpecial`**:

- **Как работает взаимодействие клавишей `Use` (`E`):**
  1. `PlayerController` пускает луч на дистанцию `MaxUseDist` и ищет на коллайдере `InteractableComponent`.
  2. Показывает подсказку (`Tooltip`) в HUD.
  3. При нажатии `Use` вызывает `InteractableComponent.OnActivate(player)`.
  4. Наследники `InteractableComponent`:
     - `SpecialInteractableComponent` — вызывает назначенный `ActionSpecial` (самый универсальный!).
     - `DoorInteractableComponent` — открывает/закрывает дверь.
     - `ActorInteractableComponent` — запускает взаимодействие с NPC (`ActorInteractionComponent`).
     - `TooltipInteractableComponent` — просто показывает подсказку при наведении.

**Встроенные `ActionTrigger` (источники событий):**
- `OnStartTrigger` — при старте сцены.
- `OnTriggerEnterTrigger` / `OnTriggerExitTrigger` — вход/выход игрока из `Collider (IsTrigger)`.
- `OnActorEnterTrigger` — вход любого актёра/NPC в триггер.
- `ButtonPressTrigger` — нажатие заданной кнопки.
- `NavigationNodeReachedTrigger` — когда NPC дошёл до `NavigationNode`.
- `CampaignFlagTrigger` — срабатывает при наличии флага кампании.
- `QuestStageTrigger` — срабатывает на нужной стадии квеста.

**Встроенные `ActionSpecial` (действия):**
- *Поток выполнения и фильтры:* `ActionSpecialSplitter` (вызвать несколько экшенов сразу), `ActionSpecialDelay` (задержка), `ActivatorFilter`, `ConditionalFilter` (проверка условий RPG), `InventoryItemFilter` (проверка ключа/предмета).
- *Сцена и мир:* `ChangeSceneSpecial` (переход в другую сцену + точка спавна), `SpawnEntitySpecial`, `SpawnActorSpecial`, `SpawnEffectSpecial`, `InstantiatePrefabSpecial`, `DestroyObjectSpecial`, `ToggleObjectSpecial`, `ToggleComponentSpecial`.
- *Двери и движение:* `SlidingDoorSpecial`, `SwingingDoorSpecial`, `GenericTranslateScript`, `GenericRotateScript`.
- *RPG и скрипты:* `InitiateDialogueSpecial` (запуск диалога!), `MicroscriptSpecial` (выполнение микроскрипта: выдать предмет, поставить флаг, двинуть квест), `ScriptExecuteSpecial` (вызов `[CCScript]`), `UnityEventSpecial`, `DynamicInvocationSpecial`, `HUDMessageSpecial`, `PlaySoundSpecial`.

> **Важно:** у `ActionTrigger` есть флаги `Persistent` (сохранять ли факт срабатывания в `LocalStore` сцены) и `Repeatable`. Если `Persistent = true`, задавайте уникальный `SaveTag` или уникальное имя GameObject!

### 8.4. Урон и хитбоксы

- Чтобы объект получал урон, его контроллер реализует `ITakeDamage` (`TakeDamage(ActorHitInfo data)`).
- Части тела / зоны критического урона (например, голова) оформляются дочерним коллайдером с `HitboxComponent` / `ActorHitboxComponent` (множитель урона, материал попадания `HitMaterial`).
- `ColliderHitMaterial` на обычной геометрии определяет звук и `HitPuff` при ударе/выстреле (`HitWood`, `HitStone`, `HitMetal`, `HitDirt`, `HitMeat` и т.д.).

---

## 9. RPG-подсистемы (`RPGGame`)

### 9.1. Персонаж, характеристики и формулы (`CharacterModel`, `RpgValues`)

- Стартовый персонаж загружается из **`Assets/Resources/Data/RPGDefs/init_player.json`** при `GameState.LoadInitial()`.
- `CharacterModel` хранит:
  - `HealthFraction`, `EnergyFraction`, `ShieldsFraction`, `MagicFraction` (в сейвах хранятся доли `0..1`, реальные значения вычисляются от `DerivedStats.MaxHealth` и т.д.).
  - `Level`, `Experience`, `BaseStats`, `DerivedStats` (пересчитывается через `UpdateStats()`), `Conditions` (баффы/дебаффы), `Inventory`, `Equipped`.
- Все RPG-формулы (макс. HP, переносимый вес, урон, скрытность, опыт до уровня, скорость) централизованы в `RpgValues` → `RpgDefaultValues`.
- **Как переопределить формулы под свою игру** без правки `CommonCoreGame`: создайте класс, реализующий `IRpgDefaultValues` (или наследник `RpgDefaultValues`), и повесьте на него атрибут `[RpgDefaultValuesOverride]` — `RpgModule` найдёт и подключит его автоматически!

### 9.2. Предметы и инвентарь (`InventoryModel`)

Все предметы загружаются из JSON-файлов в **`Assets/Resources/Data/Items/*.json`**. Один файл может содержать один или несколько предметов. У каждого предмета два блока: `model` (логика и параметры с обязательным `$type`) и `def` (название, иконка из `Resources/UI/Icons/`, описание).

**Доступные классы `model` (`$type`):**
1. `CommonCore.RpgGame.Rpg.MiscItemModel, Assembly-CSharp` — квестовые предметы, ключи, хлам.
2. `CommonCore.RpgGame.Rpg.AidItemModel, Assembly-CSharp` — расходуемые предметы (лечение `Health`, `Energy`, `Magic`, `Shields`, `Condition`).
3. `CommonCore.RpgGame.Rpg.ComboAidItemModel, Assembly-CSharp` — расходуемые с несколькими эффектами.
4. `CommonCore.RpgGame.Rpg.ArmorItemModel, Assembly-CSharp` — броня (`Slot`, `DamageResistance`, `DamageThreshold`).
5. `CommonCore.RpgGame.Rpg.MeleeWeaponItemModel, Assembly-CSharp` — холодное оружие (`Damage`, `Reach`, `Rate`, `ViewModel`).
6. `CommonCore.RpgGame.Rpg.RangedWeaponItemModel, Assembly-CSharp` — огнестрельное/луки/арбалеты (`Damage`, `AType`, `MagazineSize`, `Projectile`, `ViewModel`, `Recoil`, `Spread`).
7. `CommonCore.RpgGame.Rpg.DummyWeaponItemModel, Assembly-CSharp` — пустое оружие / предмет в руках.
8. `CommonCore.RpgGame.Rpg.AmmoItemModel, Assembly-CSharp` — боеприпасы (стакаются).
9. `CommonCore.RpgGame.Rpg.MoneyItemModel, Assembly-CSharp` — валюта (`GameParams.DefaultMoneyType = "Gold"`).

**Скриптовые хуки предметов** (задаются в JSON как имена `[CCScript]`): `OnAdd`, `OnRemove`, `OnEquip`, `OnUnequip`, `OnApply`, `OnQuantityChange`, `OnFire`, `OnReload`.

**Работа с инвентарём из C#:**
```csharp
var inv = GameState.Instance.PlayerRpgState.Inventory;
inv.AddItem("medkit", 2);
int count = inv.CountItem("medkit");
inv.UseItem("medkit", 1); // удалить 1 шт.
```

**Общие контейнеры (сундуки/торговцы):** задаются в `Assets/Resources/Data/RPGDefs/init_containers.json` и доступны через `GameState.Instance.ContainerState["DemoTrader"]`. Открытие UI контейнера/торговли: `ContainerModal.PushModal(...)`.

### 9.3. Квесты (`QuestModel`)

Квесты описываются в **`Assets/Resources/Data/Quests/*.json`** (новый формат с блоком `"def"`):

```json
{
  "WinterFirewood": {
    "def": {
      "NiceName": "Дрова для деревни",
      "Image": "quest_demo",
      "Description": "В деревне заканчиваются дрова перед метелью.",
      "Stages": {
        "10": "Собрать 5 вязанок хвороста на зимней поляне",
        "20": "Отнести хворост старосте",
        "-1": "Дрова доставлены, жители спасены от холода",
        "-2": "Вы отказались помогать деревне"
      }
    }
  }
}
```

**Конвенция стадий:** `0` — не начат, `> 0` — активен (отображается в активных в журнале), `< 0` — завершён/провален (переносится в завершённые).

### 9.4. Диалоги, монологи, условия и микроскрипты (`Dialogue`)

- **Диалоги** лежат в **`Assets/Resources/Data/Dialogue/<DialogueName>.json`**.
- **Монологи** (короткие реплики при обращении к второстепенным NPC) лежат в **`Assets/Resources/Data/Monologue/<Name>.json`**.
- **Портреты и фоны** — в `Assets/Resources/Dialogue/char/` и `Assets/Resources/Dialogue/bg/`.

**Запуск диалога:**
- Из инспектора: компонент `InitiateDialogueSpecial` (указать имя JSON-файла без `.json` и `Pause = true`) + привязать к `ActorInteractionComponent` или `SpecialInteractableComponent`.
- Из C#:
  ```csharp
  using CommonCore.RpgGame.Dialogue;

  DialogueInitiator.InitiateDialogue("DemoFlavia", pause: true, callback: () => {
      Debug.Log("Диалог завершён");
  });
  // Или async/await:
  await DialogueInitiator.RunDialogueAsync("DemoFlavia", pause: true);
  ```

**Базовая структура JSON-диалога:**
- `default`: имя стартового фрейма (или `"base"`).
- `frames`: словарь фреймов. Типы (`type`): `"text"`, `"choice"`, `"image"`, `"blank"`.
- Переходы (`next`): `"this.frameName"` (в этом же файле), `"OtherDialogue.frameName"` (переход в другой диалог), `"meta.return"` / `"meta.exit"` (закрыть диалог).
- Условия (`conditional`, `showCondition`, `hideCondition`): поддерживают `flag`, `noflag`, `item` (`greater`/`equal`/`less`...), `variable`, `quest` (`started`/`finished`/число), `actorvalue`/`av`, `playerFlag`, `sessionFlag`, `exec` (вызов `[CCScript]`).
- Скилл-чеки на вариантах ответа (`skillCheck`): `stat` или `skill`, `checkType` (`hard`/`soft`), `greaterEqual`, `passNext`, `failNext`.
- Микроскрипты (`microscript`): массив действий — `flag` (`set`/`toggle`), `item` (`give`/`take`), `variable` (`set`/`add`), `quest` (`start`/`set`/`add`/`finish`), `av` (`set`/`add`), `playerFlag`, `exec` (вызов `[CCScript]`).
- **Отложенные события (`DelayedEvents`)**: к любой команде микроскрипта можно добавить `"delay": 60, "delayType": "world"` (`real` / `game` / `world`) — событие выполнится позже и сохранится в сейв!

### 9.5. Игрок (`PlayerController`) и NPC (`ActorController`)

- **Игрок (`spec_player.prefab` / `spec_player_village.prefab`):**
  Модульная композиция: `PlayerController` (ядро, взаимодействие `Use`, получение урона) + `PlayerMovementComponent` (ходьба, бег, прыжок, присед, урон от падения + **управление анимациями `HandleAnimation()`**) + `PlayerWeaponComponent` (опционально — оружие 2D/3D, ADS, отдача, перезарядка) + `PlayerShieldComponent` (опционально — щит) + `PlayerDeathComponent` + `PlayerRestorableComponent` + `CameraRoot` (`Main Camera` для 3-го лица, `FP Camera` для 1-го лица, `GunCamera`).
  - В сцене `Village` подключён `spec_player_village` с моделью **`Survivalist_Model`** (`Assets/Survivalist/Prefab/Survivalist (4).prefab`) и контроллером **`Assets/TerrainLayers/Winter/Player/SurvivalistPlayer.controller`**.
  - `PlayerMovementComponent.HandleAnimation()` автоматически обновляет параметры `Animator` (если они есть в контроллере): `Speed` (`0` = Idle, `1.6` = Crouch, `2` = Walk, `6` = Sprint с плавным `Lerp`), `MotionSpeed`, `Grounded`, `Jump`, `FreeFall`.
  - В режиме 1-го лица (`DefaultPlayerView = PreferFirst`) модель переходит в `ShadowCastingMode.ShadowsOnly` (отбрасывает живую анимированную тень), а по клавише **`V`** (`ChangeView`) включается 3-е лицо с полной 3D-моделью.

### 9.6. Ассет персонажа Survivalist (`Assets/Survivalist/`)

- **Базовый риг:** `Assets/Survivalist/Basemesh/SK_Military_Survivalist.fbx` — стандартный **Unity Humanoid** (`SK_Military_SurvivalistAvatar`), совместимый с любыми Humanoid-анимациями (включая `StarterAssets` и `Assets/Kevin Iglesias/Human Animations/`).
- **Модульная экипировка (можно включать/выключать на `Survivalist_Model` прямо в инспекторе):**
  - Тело и одежда: `SK_Military_Head1`, `SK_Military_Shirt3`, `SK_Military_Pants2`, `SK_Military_Boots3`, `SK_Military_Male_Arms1` (голые руки) / `SK_Military_Male_Arms1_Gloves1` (перчатки).
  - Снаряжение: `SK_Military_Cap1` (кепка/шапка), `SK_Military_Vest1` / `SK_Military_Vest1_4` (жилет без/с подсумками), `SK_Military_Backpack1` / `SK_Military_Backpack1_vest` (рюкзак).
  - Отдельная группа `FPS_HANDS` (отключена по умолчанию) — руки для вида от первого лица (`SK_Miliary_FPS_Arms*`).
- **Готовые скины и материалы:**
  - Для текущего **Built-in RP** используются материалы из **`Assets/Survivalist/Materials/`** (шейдер `Autodesk Interactive`, по 2–4 скина на каждый элемент одежды). Папки `Materials URP/` и `Materials HDRP/` не использовать в Built-in RP.
  - 4 готовых префаба: `Survivalist (1)` (базовый серый/синие джинсы), `Survivalist (2)` (олива + кепка + рюкзак), `Survivalist (3)` (бронежилет + перчатки), `Survivalist (4)` (полный тёмный тактический комплект с жилетом, подсумками, рюкзаком, перчатками и кепкой — **используется сейчас в `spec_player_village`**).
- **Анимации (`StarterAssetsThirdPerson` → `SurvivalistPlayer.controller`):**
  - Клипы лежат в `Assets/Survivalist/StarterAssets/ThirdPersonController/Character/Animations/`: `Idle`, `Walk_N`, `Run_N`, `JumpStart`, `InAir`, `JumpLand`, `Walk_N_Land`, `Run_N_Land`.
  - В `SurvivalistPlayer.controller` по умолчанию заданы `MotionSpeed = 1` и `Grounded = true`; на `Animator` всегда держите `applyRootMotion = false` и `cullingMode = AlwaysAnimate`.
  - В `Assets/Survivalist/StarterAssets/Editor/StarterAssetsDeployMenu.cs` и `ThirdPersonStarterAssetsDeployMenu.cs` добавлена защита `&& CINEMACHINE_PRESENT`, чтобы не ломалась компиляция без пакета Cinemachine.
- **NPC / Враги (`ActorController`, пример: `Assets/Resources/Entities/npc_engineer.prefab`):**
  Модульная композиция: `ActorController` (AI FSM: `Idle`, `Wandering`, `Chasing`, `Attacking`, `Fleeing`, `Hurting`, `Dead`, `Scripted*`; HP, сопротивления, фракция `Faction`, `OnDeathSpecial`, `GrantXpOnDeath`) + `GenericActorMovementComponent` (на базе `NavMeshAgent` + `CharacterController`) + `ActorAttackComponent` + `ActorAnimationComponent` (или `FacingSpriteActorAnimationComponent` для 2D-спрайтовых врагов) + `ActorInteractionComponent` + `LocalRestorableComponent` + дочерний `InteractBox` (`ActorInteractableComponent`).
- **Фракции (`Assets/Resources/Data/RPGDefs/factions.json`):** определяют отношения `Friendly` / `Neutral` / `Hostile` между `Player`, `Neutral`, `Monster`, `ChaoticEvil` и вашими кастомными фракциями.

---

## 10. UI, HUD, внутриигровое меню (IGUI) и темизация

- **UIRoot:** все динамические UI-элементы инстанцируются в `CoreUtils.GetUIRoot()`.
- **HUD:** `WorldSceneController` загружает `UI/DefaultWorldHUD` (`RpgHUDController`), либо префаб из поля `HudOverride` (в `Village` сейчас стоит `DefaultHUD`).
- **IGUI (внутриигровое меню по клавише меню / Tab / Esc):** `IngameMenuController` автоматически собирает вкладки из `UIModule.SortedIGUIPanels` (Character, Inventory, Journal, Map, Save, Load, Options, System).
- **Добавление своей вкладки в IGUI:**
  ```csharp
  // Например, в конструкторе вашего CCModule или в [CCScriptHook(Hook = ScriptHook.AfterModulesLoaded)]
  var ui = CCBase.GetModule<UIModule>();
  ui.RegisterIGUIPanel("CraftingPanel", priority: 450, niceName: "Крафт",
      prefab: CoreUtils.LoadResource<GameObject>("UI/CraftingPanel"));
  ```
- **Модальные окна (`CommonCore.UI.Modal`):**
  ```csharp
  Modal.PushMessageModal("Вы нашли старый ключ.", "Находка", null, () => { /* закрыто */ });
  Modal.PushConfirmModal("Разжечь костёр?", "Костёр", null, null, null, (status, tag, confirmed) => {
      if (confirmed) { /* действие */ }
  });
  ```
- **Темизация:** `UIModule` автоматически применяет `DefaultTheme` (`UIThemeAsset`) ко всем UI-элементам (кроме помеченных `NonThemableElement`).

---

## 11. Пошаговые рецепты разработки (How-To Cookbook)

### Рецепт 1: Создать новую игровую сцену мира
1. Создайте новую сцену в `Assets/Scenes/World/MyNewScene.unity` и **обязательно добавьте её в Build Settings** (`File → Build Profiles / Build Settings`).
2. Создайте пустой корневой объект **`WorldRoot`** в `(0, 0, 0)` и повесьте на него `WorldSceneController`.
   - Настройте `PlayerPrefabOverride` (оставьте пустым для стандартного `spec_player` или укажите `spec_player_village`), `HudOverride`, `SetMusic`, `AllowQuicksave`.
3. Внутри `WorldRoot` создайте пустой объект **`DefaultPlayerSpawn`** с компонентом `PlayerSpawnPoint` (ориентируйте синюю стрелку Z туда, куда должен смотреть игрок при спавне).
4. Всех NPC, интерактивные объекты, предметы, двери и сундуки размещайте **внутри `WorldRoot`**, давая каждому уникальное имя (TID).
5. Если в сцене будут NPC на `NavMeshAgent` — добавьте `NavMeshSurface` (пакет `com.unity.ai.navigation` уже установлен) и запеките NavMesh.

### Рецепт 2: Переход между сценами в конкретную точку спавна
- **В редакторе (без кода):**
  1. Поставьте в целевой сцене внутри `WorldRoot` объект с `PlayerSpawnPoint` и уникальным именем, например `SpawnFromForest`.
  2. В исходной сцене создайте объект с `Collider (IsTrigger = true)` + `OnTriggerEnterTrigger` (или `SpecialInteractableComponent` на двери) → подключите `ChangeSceneSpecial`.
  3. В `ChangeSceneSpecial` укажите `Scene = "MyNewScene"` и `SpawnPoint = "SpawnFromForest"`.
- **Из C#:**
  ```csharp
  MetaState.Instance.Intents.Add(new PlayerSpawnIntent("SpawnFromForest", false));
  SharedUtils.ChangeScene("MyNewScene");
  ```

### Рецепт 3: Создать нового NPC с диалогом и квестом
1. Продублируйте `Assets/Resources/Entities/npc_engineer.prefab` → переименуйте в `Assets/Resources/Entities/npc_hunter.prefab`.
2. На корневом `ActorController` установите **`EditorFormID = "npc_hunter"`**, `Faction = "Neutral"`, `Aggressive = false`.
3. Создайте диалог `Assets/Resources/Data/Dialogue/HunterTalk.json` (можно взять за основу `DemoFlavia.json`), в котором в `microscript` запускается ваш квест:
   ```json
   "microscript": [
     { "quest": "WinterFirewood", "start": 10 },
     { "flag": "TalkedToHunter", "set": true }
   ]
   ```
4. Создайте описание квеста в `Assets/Resources/Data/Quests/winterfirewood.json`.
5. На префабе `npc_hunter` добавьте `InitiateDialogueSpecial` (`Dialogue = "HunterTalk"`, `Pause = true`) и привяжите его в `ActorInteractionComponent` (и задайте `Tooltip = "Поговорить с охотником"` на `InteractBox/ActorInteractableComponent`).
6. Поставьте `npc_hunter` в сцену внутри `WorldRoot` и дайте экземпляру уникальное имя (TID), например `NPC_Hunter_Glade` (**не** оставляйте имя равным `FormID`!).

### Рецепт 4: Создать новый предмет и положить его в мир
1. Создайте JSON-файл `Assets/Resources/Data/Items/firewood.json`:
   ```json
   {
     "firewood": {
       "model": {
         "$type": "CommonCore.RpgGame.Rpg.MiscItemModel, Assembly-CSharp",
         "Name": "firewood",
         "Weight": 2.0,
         "Value": 5.0,
         "MaxCondition": 1.0,
         "Unique": false,
         "Essential": false
       },
       "def": {
         "NiceName": "Вязанка дров",
         "Image": "key_yellow",
         "Description": "Сухие еловые ветки для костра."
       }
     }
   }
   ```
   *(Иконку положите в `Assets/Resources/UI/Icons/firewood.png` и укажите `"Image": "firewood"`.)*
2. Для размещения на земле скопируйте `Assets/Resources/Entities/spec_item.prefab` (или создайте объект внутри `WorldRoot` с `ItemController`, `LocalRestorableComponent` и дочерним `SpecialInteractableComponent`), укажите на `ItemController` поле `ItemId = "firewood"`, `Quantity = 1`, замените 3D-модель и задайте уникальное имя экземпляра (`Item_Firewood_01`).

### Рецепт 5: Создать интерактивный объект (костёр / записка / сундук)
1. Поместите 3D-объект внутри `WorldRoot` с уникальным именем (`Campfire_01`).
2. Добавьте `Collider` (для raycast игрока) и компонент `SpecialInteractableComponent` (`Tooltip = "Разжечь костёр"`).
3. Подключите цепочку `ActionSpecial` (можно на том же объекте):
   - `InventoryItemFilter` (проверяет наличие `firewood`, может забрать предмет) →
   - `ActionSpecialSplitter` →
     - `ToggleObjectSpecial` (включает дочерний `ParticleSystem` огня и `Light`),
     - `PlaySoundSpecial` (звук огня),
     - `MicroscriptSpecial` (ставит флаг `CampfireLit = true` и продвигает квест),
     - `HUDMessageSpecial` («Костёр разгорелся»).
4. Если объект должен помнить своё состояние после перезахода в сцену — добавьте `LocalRestorableComponent` (или `Persistent = true` на триггере).

---

## 12. Важные нюансы и частые ошибки (Pitfalls)

1. **Built-in RP при наличии URP/HDRP пакетов в `Packages/`:**
   - Активный рендер-пайплайн проекта — **Built-in** (`GraphicsSettings.defaultRenderPipeline == null`).
   - Ассеты из `Assets/TerrainSampleAssets/Prefabs/` используют URP-шейдер `Shader Graphs/TerrainGrass`, который **невидим в Built-in RP**. Для любой новой растительности или материалов используйте Built-in шейдеры (`Standard`, `Nature/Terrain/Standard`, кастомные Surface-шейдеры вроде `Custom/WinterFoliage`, `Custom/WinterTreeNeedles`, `Custom/WinterTreeBark`).
2. **Всё, что сохраняется или спавнится, должно быть внутри `WorldRoot`:**
   - `WorldSceneController.Commit()` ищет `RestorableComponent` только среди дочерних объектов `WorldRoot`.
   - `WorldUtils.FindDefaultPlayerSpawn()` также ищет `PlayerSpawnPoint` только внутри `WorldRoot`.
3. **Уникальность TID (`gameObject.name`) vs FormID (`EditorFormID`):**
   - Если у двух объектов с `LocalRestorableComponent` одинаковые имена в сцене — при сохранении они перезапишут друг друга (`Committed an object with duplicate TID`).
   - Если имя экземпляра совпадает с `EditorFormID`, `BaseController` выдаст предупреждение (`TID is the same as FID`).
4. **Не запускайте игровые сцены в обход `InitScene` с отключённым `AutoInit`:**
   - При нажатии Play в `Village.unity` редактор сам кратковременно прыгнет в `InitScene` и вернётся обратно (это нормальное поведение `StartupPolicy.Asynchronous`).
   - Если вы меняли `CoreParams.InitialScene`, проверяйте, что целевая сцена добавлена в Build Settings!
5. **Пути в `CoreUtils.LoadResource<T>(path)`:**
   - Никогда не пишите `"Assets/Resources/..."`, `"Core/..."` или `"Game/..."` в начале пути и не указывайте расширение файла. Правильно: `"Entities/npc_engineer"`, `"Data/Items/medkit"`, `"UI/DefaultWorldHUD"`.
6. **Используйте `PlayerFlags`, а не устаревшие флаги:**
   - Поля `PlayerController.PlayerInControl` и `PlayerWeaponComponent.AttackEnabled` помечены `[Obsolete]`. Управляйте ограничениями игрока через `GameState.Instance.PlayerFlags` (или `WorldSceneController.TempPlayerFlags` на время одной сцены).
7. **Работа с `Terrain` в Unity 6:**
   - При генерации деталей (`SetDetailLayer`) проверяйте `terrainData.detailScatterMode`: в `CoverageMode` значения идут от `0` до `255`, а в `InstanceCountMode` — буквально количество инстансов на ячейку. Сейчас на `Terrain` установлен `InstanceCountMode`.
   - Деревья с кастомными Built-in шейдерами требуют достаточно большого `terrain.treeBillboardDistance` (сейчас `360`) и `treeMaximumFullLODCount` (`500`), чтобы вблизи поляны рендерились полноценные 3D-меши, а не пустые/плоские билборды.
8. **Встроенная справка в репозитории:**
   - Дополнительные оригинальные заметки по синтаксису диалогов, хукам предметов и строковым подстановкам лежат в папке `Reference/` (`dialogue reference.txt`, `scripts for inventory items.txt`, `string sub aliases.txt`, `CommonCore Documentation.docx`).
