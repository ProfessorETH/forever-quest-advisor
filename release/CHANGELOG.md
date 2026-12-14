## 0.1.0-beta.60

- Исправлен режим «Только шмот». Вещи получают время сканирования и снова участвуют в сравнении после полного скана. Цены материалов сохраняются.
- Пустой ответ больше не заменяет предыдущие цены. Если полный снимок отсутствует, аддон показывает «Нет полного скана» и может использовать историю Auctionator.
- При импорте из Auctionator ID вещи можно получить из ссылки. Рядом с датой сканирования показано количество сохранённых позиций.

### English

- Gear-only scans now timestamp items correctly and refresh upgrade comparisons after a full scan without clearing material prices.
- Empty responses no longer overwrite saved prices. Missing full scans are shown explicitly and Auctionator history can be used as a fallback.
- Auctionator imports can recover item IDs from links. The scan timestamp now includes the number of saved entries.
