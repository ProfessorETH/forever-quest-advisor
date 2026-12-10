# Проект и источники

[На главную](../README.md) · [Аудит и план работ](../release/AUDIT.md)

## Источники данных

Данные о наградах, связях и наблюдаемых точках заданий собраны из [наблюдений Efficient Games по WoW Forever](https://github.com/JIVESCORP/eg-link-output-wowf/tree/af8630288080eb3b65c1f131ed19fe21afec1a98/data/wowf) по лицензии [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Скрипты в `release/` объединяют два снимка и извлекают компактные записи для аддона. Точки цепочки в Танарисе сверены по [ForeverDB](https://www.foreverdb.app/en/forever/quests/1690/wastewander-justice) и [Icy Veins](https://db.icy-veins.com/wow-forever/quests/1690). Для спотов фарма используются [The Forever Guides](https://theforeverguides.com/leveling/best-grinding-spots-30-60/), [The Salty Bobber](https://thesaltybobber.com/forever/hunter-pets/charge/), [ForeverGold](https://forevergold.dad/farm/level-40), [Umbral Market](https://umbralmarket.com/forever/gold/farming-spots) и [ForeverStacks](https://foreverstacks.com/farm/).

HD-установщик читает локальное хранилище клиента с помощью [OpenMap](https://github.com/openmap-world/openmap/blob/main/tools/casc/casc.py) по лицензии MIT. Исходная география и рисунки карты принадлежат Blizzard.

## Лицензия

Собственный код Forever Quest Advisor распространяется по [лицензии MIT](../LICENSE). Импортированные данные заданий из Efficient Games распространяются по CC BY 4.0 с атрибуцией выше. Графика и название проекта находятся вне области действия MIT.

The original project code is MIT-licensed. Imported Efficient Games quest data remains under CC BY 4.0 with the attribution above. Artwork and the project name are outside the scope of the MIT license.

## Выпуск обновлений

Измени `## Version` в TOC и обнови `release/CHANGELOG.md`. Отправь в GitHub тег `v<версия>` на коммите с этими изменениями. GitHub Actions проверит версию, соберёт архив с суффиксом `-forever.zip` и опубликует его с контрольной суммой. Теги с суффиксом вроде `-beta.1` создают предварительный релиз. Локальная сборка запускается через `./release/Build-Release.ps1`.

Проект CurseForge использует ID `1863747`. GitHub Actions публикует ZIP в Releases, проверяет его контрольную сумму и отправляет тот же ZIP в CurseForge на модерацию. В настройках Actions используются переменная `CURSEFORGE_PROJECT_ID` и секрет `CF_API_TOKEN`. Ручной запуск задачи **Publish Forever release** из вкладки Actions проверяет подключение без публикации файла. Порядок загрузки описан в [документации CurseForge](https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api).
