![Forever Quest Advisor](docs/cover.png)

**Что сделать сейчас, куда идти и какая награда пригодится твоему персонажу.**

Аддон для **World of Warcraft Forever 1.60.1**. Он читает твой журнал, подбирает задания по уровню и расстоянию, ведёт к цели и сравнивает награды с экипировкой.

[Скачать ZIP](https://github.com/ProfessorETH/forever-quest-advisor/releases) · [Руководство](https://github.com/ProfessorETH/forever-quest-advisor/blob/main/docs/guide.md) · [Discord](https://discord.gg/qNVnYUPdAf) · [☕ Поддержать проект](https://github.com/ProfessorETH/forever-quest-advisor/blob/main/docs/support.md)

![Атлас Бесплодных земель с метками, журналом и пергаментной карточкой задания](https://raw.githubusercontent.com/ProfessorETH/forever-quest-advisor/main/.previews/atlas.jpg)

**[CurseForge](https://www.curseforge.com/wow/addons/forever-quest-advisor)** · [План версии 1.0](docs/roadmap-1.0.md)

В WowUp выберите Forever → Install from URL и вставьте адрес репозитория `https://github.com/ProfessorETH/forever-quest-advisor`. Для предварительных выпусков выберите канал Beta.

## В игре

**L → События** открывает календарь праздников, ярмарок и полей боя. Таймеры со знаком ~ рассчитаны по опубликованному расписанию. Праздничное оформление гида можно отключить в том же окне.

| Маршруты по зонам | Экипировка |
| --- | --- |
| [![Зоны, порядок сдачи заданий и суммарные награды](https://raw.githubusercontent.com/ProfessorETH/forever-quest-advisor/main/.previews/world-routes.jpg)](https://github.com/ProfessorETH/forever-quest-advisor/blob/main/.previews/world-routes.jpg) | [![Примерка, разница характеристик и давность цены](https://raw.githubusercontent.com/ProfessorETH/forever-quest-advisor/main/.previews/character-gear.jpg)](https://github.com/ProfessorETH/forever-quest-advisor/blob/main/.previews/character-gear.jpg) |
| Причина приоритета, шаги маршрута, опыт и золото. | Сравнение квестовых наград и вещей с аукциона, примерка и давность цены. |

Кадры сняты в `beta.26`. В разделе **Releases** лежат опубликованные сборки. Текущий код и эти скриншоты находятся в `main`.

## Быстрый старт

1. Скачай `-forever.zip` из [GitHub Releases](https://github.com/ProfessorETH/forever-quest-advisor/releases) и распакуй папку `ForeverQuestAdvisor` в `World of Warcraft/_forever_/Interface/AddOns`.
2. Запусти игру или введи `/reload`. **L** открывает обзор, **M** — атлас, **ЛКМ** по заданию раскрывает цели, **ПКМ** ставит маршрут.
3. Язык меняется в правом верхнем углу обзора. Доступны **RU**, **EN** и **DE**.

### Аукцион и личные сообщения в текущем коде

У аукциониста открой **L → Аукцион → Полный скан**. Дождись завершения, не закрывая аукцион и не запуская другой поиск. Если сервер ещё не разрешает полный скан, можно просматривать отдельные лоты. Советник сравнит подходящую экипировку с надетыми вещами и покажет улучшения до четырёх уровней вперёд. Выбери вещь и наведи на другую для того же слота. Оценка по характеристикам приблизительная. Перед покупкой проверь наличие лота и цену. Без полного скана используются просмотренные предложения и история цен, где могут отсутствовать случайные бонусы.

Ветка определяется по вложенным талантам. Для ручного выбора введи `/fqa spec 1`, `/fqa spec 2` или `/fqa spec 3` в порядке веток слева направо. Вернуть автоматический выбор можно командой `/fqa spec auto`.

**L → Сообщения** или `/fqa chat` открывает переписку и список друзей WoW. Выбери друга или введи имя и нажми **+**. Напиши сообщение и нажми **Enter**. Крестик скрывает окно. Кнопка **Выключить** прекращает сбор сообщений и очищает диалоги. В памяти остаётся до 100 сообщений на диалог, до 50 собеседников. При перезагрузке интерфейса переписка очищается.

Во вкладке **Каналы** шестерёнка переключает выбор отображаемых чатов. Настройки сохраняются для персонажа. Нумерованные каналы берутся из текущих подписок игры. Скрытие канала не меняет подписки WoW. У друзей Battle.net отображаются доступные персонажи WoW, специализация зависит от данных осмотра.

Встроенные база заданий и сканер аукциона работают самостоятельно. QuestieDB может дополнить метки, Auctionator — историю цен. Базовые функции доступны сразу после установки. На [CurseForge](https://www.curseforge.com/wow/addons/forever-quest-advisor) выберите канал Release для стабильных обновлений. Версия там может отставать от текущего кода в GitHub.

В текущей базе на GitHub **5 394 заданий**, **2 571 с точками выдачи или сдачи**, **1 165 с точками целей** и **185 наблюдавшихся мест фарма**. Метки взяты из игровых наблюдений. Если по заданию есть данные только об одном этапе, остальные точки появятся по мере подтверждения. [Как устроена база](https://github.com/ProfessorETH/forever-quest-advisor/blob/main/docs/project.md)

**English.** Quest priorities, map pins and gear comparisons for WoW Forever. Press **L** for the advisor, **M** for the atlas, and right-click a quest for directions.

**Deutsch.** Questprioritäten, Kartenmarkierungen und Ausrüstungsvergleiche für WoW Forever. **L** öffnet die Übersicht, **M** den Atlas. Rechtsklick auf eine Quest startet die Wegführung.

## Проект

- [Настройки, команды и HD-карта](https://github.com/ProfessorETH/forever-quest-advisor/blob/main/docs/guide.md) · [Аудит и план работ](https://github.com/ProfessorETH/forever-quest-advisor/blob/main/release/AUDIT.md)
- [Сообщить об ошибке или предложить идею](https://github.com/ProfessorETH/forever-quest-advisor/issues/new) · [Discord](https://discord.gg/qNVnYUPdAf)
- В игре — **Очкобус Парк**. Для сотрудничества — [@ProfesssorETH](https://t.me/ProfesssorETH).
- Код под [MIT](LICENSE). Данные Efficient Games под CC BY 4.0. [Источники и атрибуция](https://github.com/ProfessorETH/forever-quest-advisor/blob/main/docs/project.md)

[☕ Поддержать Forever Quest Advisor · Support the project](https://github.com/ProfessorETH/forever-quest-advisor/blob/main/docs/support.md)
