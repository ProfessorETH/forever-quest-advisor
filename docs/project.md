# Проект и источники

[На главную](../README.md) · [Аудит и план работ](../release/AUDIT.md)

## Источники данных

Каталог заданий и награды берутся из трёх последних снимков закреплённой ревизии. Импорт точек использует ещё девять снимков. Для старта и сдачи сверяются ID и название задания, для наблюдений по целям дополнительно сверяются тип, ID и количество. Для фарма берутся наблюдавшиеся места, где выбранный материал выпал несколько раз и есть несколько отдельных координат добычи. Это данные игроков, поэтому часть условий выдачи и точек по-прежнему неизвестна. В частности, список квестов, которые персонаж сдал перед началом другого, сам по себе не подтверждает обязательную цепочку. [Efficient Games для WoW Forever](https://github.com/JIVESCORP/eg-link-output-wowf/tree/4b50025901f5978b3316423de0987830645e38ad/data/wowf) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

`node release/Import-QuestDB.mjs --coverage` обновляет файл базы и печатает разбивку по картам и типам целей без координат. Точки цепочки в Танарисе сверены по [ForeverDB](https://www.foreverdb.app/en/forever/quests/1690/wastewander-justice) и [Icy Veins](https://db.icy-veins.com/wow-forever/quests/1690). Для ручной подборки фарма используются [The Forever Guides](https://theforeverguides.com/leveling/best-grinding-spots-30-60/), [The Salty Bobber](https://thesaltybobber.com/forever/hunter-pets/charge/), [ForeverGold](https://forevergold.dad/farm/level-40), [Umbral Market](https://umbralmarket.com/forever/gold/farming-spots) и [ForeverStacks](https://foreverstacks.com/farm/).

Для Лесоречья в карточке Призрачной Пасти отмечены участки вдоль реки, на которых наблюдали моба. Карточка побега Джом-Джома уточняет, что выдача внутри пещеры, и куда вести Джом-Джома. [Наблюдения по Призрачной Пасти](https://kovarel.com/wow-forever/npcs/263380-ghostmaw) · [Побег Джом-Джома](https://www.foreverdb.app/en/forever/quests/94556/jom-jom-s-escape)

Для «Шаг первый: камень» добавлены координаты Пузожора на выдаче, Хамура на сдаче и проверка событий цепочки Клагобоя. [Координаты и связи заданий](https://azeroth.wiki/forever/quests/step-one-rock) · [Подтверждённое игроками открытие цепочки](https://www.wowhead.com/forever/quest=95183/step-one-rock)

Запасные транспортные метки и входы в подземелья хранятся в `WorldLandmarks.lua`. Координаты отдельных остановок и входов сверены по картам и гайдам. [Причалы и вышки](https://foreverwowmap.com/transport/) · [Транспортные маршруты](https://gryphonatlas.com/forever/map) · [Полётки и входы](https://theovercity.com/map/) · [Крепость Крол’док](https://wowbocho.com/forever/dungeon/kroldok/?ui=en)

HD-установщик читает локальное хранилище клиента с помощью [OpenMap](https://github.com/openmap-world/openmap/blob/main/tools/casc/casc.py) по лицензии MIT. Исходная география и рисунки карты принадлежат Blizzard.

Слой «Весь рельеф» читает текстуры из клиента по идентификаторам и координатам из таблиц `WorldMapOverlay`, `WorldMapOverlayTile` и `UiMapXMapArt`. Для обновления индекса используется `node release/Import-MapOverlays.mjs`. [Таблицы сборки 1.60.1.71346](https://wago.tools/db2/WorldMapOverlay?build=1.60.1.71346) · [Полётка Укрытия Маршалла](https://foreverquestlog.com/flight-paths/79/) · [Выходы из Ун’Горо](https://warcraft.wiki.gg/wiki/Un%27Goro_Crater_%28Forever%29)

## Лицензия

Собственный код Forever Quest Advisor распространяется по [лицензии MIT](../LICENSE). Импортированные данные заданий из Efficient Games распространяются по CC BY 4.0 с атрибуцией выше. Графика и название проекта находятся вне области действия MIT.

The original project code is MIT-licensed. Imported Efficient Games quest data remains under CC BY 4.0 with the attribution above. Artwork and the project name are outside the scope of the MIT license.

## Выпуск обновлений

Измени `## Version` в TOC и обнови `release/CHANGELOG.md`. Отправь в GitHub тег `v<версия>` на коммите с этими изменениями. GitHub Actions проверит версию, соберёт архив с суффиксом `-forever.zip` и опубликует его с контрольной суммой. Теги с суффиксом вроде `-beta.1` создают предварительный релиз. Локальная сборка запускается через `./release/Build-Release.ps1`.

Проект CurseForge использует ID `1863747`. GitHub Actions публикует ZIP в Releases, проверяет его контрольную сумму и отправляет тот же ZIP в CurseForge на модерацию. В настройках Actions используются переменная `CURSEFORGE_PROJECT_ID` и секрет `CF_API_TOKEN`. Ручной запуск задачи **Publish Forever release** из вкладки Actions проверяет подключение без публикации файла. Порядок загрузки описан в [документации CurseForge](https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api).

### Пешие маршруты

[Сеть Sku](https://github.com/Duugu/Sku/blob/88d85f3b7a1c6982969a80b4e7ee921ba34f6ea6/SkuDB/assets/routedata_global.lua) от участников Sku. Файл Roads.lua и его данные распространяются по [GPL-3.0](../Roads-LICENSE.txt). Скрипт tools/import_roads.py отбирает связанные точки двух континентов, округляет координаты, классифицирует названия и перенумеровывает связи. Для воспроизведения передайте ему исходный routedata_global.lua по ссылке. Изменено 16 декабря 2026 года. Данные классических зон могут отличаться от Forever. Начало и конец пути привязаны к ближайшим точкам, высота не учитывается. [Аудит сети](road-audit.md). «Путь не проверен» означает отсутствие подтверждённого маршрута.

### Чары и ремесло

Recipes.lua содержит фактические ID и количества реагентов, профессии, выходы и уровни из таблиц [DB2 Forever 1.60.1.70888](https://wago.tools/db2/SpellReagents?build=1.60.1.70888), сверенных по локальной выгрузке SkillUpForever 1.9.0. Эффекты сверены по [WoWHead Forever](https://www.wowhead.com/forever/spells/professions/enchanting). Внешние аддоны для расчёта не требуются. Полнота рекомендаций зависит от клиента, профессий и снимка рынка. Чары для уже зачарованных вещей не заменяются. Оценка рецептов не подтверждает возможность передачи предмета другому игроку.

### Обучение и полуфабрикаты

Training.lua содержит ориентировочные требования и базовые цены из [CMaNGOS classic-db](https://github.com/cmangos/classic-db/tree/22b51464f1625f6ef6275771de1f5466c6f5d19e) через SkillUpForever 1.9.0. Данные отфильтрованы и преобразованы 13 декабря 2026 года, распространяются по [GPL-3.0](../Roads-LICENSE.txt). Требования могут отличаться в Forever. Для сравнения стоимости полуфабрикатов используются изученные рецепты с единичным выходом, без стоимости работы и скидок.
