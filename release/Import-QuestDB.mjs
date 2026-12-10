import { writeFile } from "node:fs/promises";

const revision = "af8630288080eb3b65c1f131ed19fe21afec1a98";
const root = `https://raw.githubusercontent.com/JIVESCORP/eg-link-output-wowf/${revision}/data/wowf`;
const builds = ["1.60.1.71309", "1.60.1.71346"];
const quests = {}, entities = {};
const sightings = {}, drops = new Map(), progress = {};
const sides = {Alliance: 1, Horde: 2};
const integer = value => Number.isSafeInteger(value) && value > 0;
const quote = value => JSON.stringify(value.replace(/[\u0000-\u001f]/g, " "));
const section = (name, records, format) => [
    `addon.questDB.${name} = {`,
    ...Object.entries(records).map(([id, entry]) => `    [${id}] = ${format(entry)},`),
    "}",
];

function addPositions(cells, positions) {
    for (const pos of positions ?? []) {
        if (!integer(pos.uiMap) || !(pos.mapX > 0 && pos.mapX <= 1 && pos.mapY > 0 && pos.mapY <= 1)) continue;
        const point = [pos.uiMap, Math.round(pos.mapX * 10000), Math.round(pos.mapY * 10000)];
        const cell = `${point[0]}:${Math.floor(point[1] / 200)}:${Math.floor(point[2] / 200)}`;
        if (!cells.has(cell)) cells.set(cell, point);
    }
}

for (const build of builds) {
    const [questFile, npcFile, creatures, objectives, loot] = await Promise.all(
        ["quests.enUS", "npcs", "creatures", "objectives", "loot"].map(async file => {
        const response = await fetch(`${root}/${build}/${file}.json`);
        if (!response.ok) throw new Error(`${file} for ${build}: HTTP ${response.status}`);
        const json = await response.json();
        if (json.meta?.license !== "CC BY 4.0") throw new Error(`Unexpected license for ${file}`);
        return json;
    }));
    Object.assign(quests, questFile.quests);
    for (const [id, entry] of Object.entries(creatures.creatures)) {
        addPositions(sightings[id] ??= new Map(), entry.positions);
    }
    for (const [id, entry] of Object.entries(npcFile.objects ?? {})) {
        addPositions(sightings[-Number(id)] ??= new Map(), entry.positions);
    }
    for (const [id, entries] of Object.entries(objectives.quests)) {
        for (const [index, entry] of Object.entries(entries)) {
            const objective = questFile.quests[id]?.objectives?.[Number(index) - 1];
            if (!objective || objective.type !== entry.type || objective.amount !== entry.required) continue;
            const key = [id, index, objective.type, objective.objectId, objective.amount].join(":");
            addPositions(progress[key] ??= new Map(), entry.positions);
        }
    }
    for (const [source, entry] of Object.entries(loot.sources)) {
        if (!/^(npc|object):\d+\|/.test(source)) continue;
        for (const [item, record] of Object.entries(entry.items ?? {})) {
            if (record.drops > 0) {
                if (!drops.has(item)) drops.set(item, new Map());
                addPositions(drops.get(item), entry.positions);
            }
        }
    }
    for (const [kind, sign] of [["npcs", 1], ["objects", -1]]) {
        for (const [id, npc] of Object.entries(npcFile[kind])) {
            if (!integer(Number(id))) throw new Error(`Invalid entity ID: ${id}`);
            if (!npc.offers && !npc.takes) continue;
            const key = sign * Number(id);
            const entity = entities[key] ??= {side: 0, places: new Map(), offers: {}, takes: {}};
            entity.side |= sides[npc.side] ?? 0;
            for (const pos of npc.positions ?? []) {
                if (!integer(pos.uiMap) || !(pos.mapX > 0 && pos.mapX <= 1 && pos.mapY > 0 && pos.mapY <= 1)) continue;
                const point = [pos.uiMap, Math.round(pos.mapX * 10000), Math.round(pos.mapY * 10000)];
                const cell = `${point[0]}:${Math.round(point[1] / 100)}:${Math.round(point[2] / 100)}`;
                if (!entity.places.has(cell)) entity.places.set(cell, point);
            }
            Object.assign(entity.offers, npc.offers);
            Object.assign(entity.takes, npc.takes);
        }
    }
}

// Tanaris pickup and turn-in checked against ForeverDB and Icy Veins.
const verified = {7407: {places: [[1446, 5240, 2850]], quests: [1690, 1691]}};
for (const [id, point] of Object.entries(verified)) {
    const entity = entities[id] ??= {side: 0, places: new Map(), offers: {}, takes: {}};
    for (const pos of point.places) entity.places.set(pos.join(":"), pos);
    for (const quest of point.quests) entity.offers[quest] = entity.takes[quest] = true;
}

const locations = {};
for (const [id, entity] of Object.entries(entities)) {
    for (const [kind, index] of [["offers", 0], ["takes", 1]]) {
        if (!entity.places.size) continue;
        for (const quest of Object.keys(entity[kind])) {
            if (quests[quest]) (locations[quest] ??= [[], []])[index].push(id);
        }
    }
}
const questRows = {};
for (const [id, quest] of Object.entries(quests)) {
    if (!integer(Number(id))) throw new Error(`Invalid quest ID: ${id}`);
    if (!integer(quest.level) || !integer(quest.minLevel)) continue;
    const races = /^[a-f0-9]+$/i.test(quest.raceMask ?? "") ? parseInt(quest.raceMask.slice(-2), 16) : 0;
    const group = [1, 21, 41, 62, 81, 83, 85, 88, 98].includes(quest.questInfoId);
    const spots = locations[id] ?? [[], []];
    questRows[id] = [quest.level, quest.minLevel, races, group ? 1 : 0, quote(quest.title || ""),
        `{${spots[0]}}`, `{${spots[1]}}`, integer(quest.startItemId) ? quest.startItemId : 0];
}
const included = Object.fromEntries(Object.entries(entities).filter(([, entity]) => entity.places.size));
const objectiveRows = {};
for (const [id, quest] of Object.entries(quests)) {
    if (!questRows[id]) continue;
    for (const [offset, objective] of (quest.objectives ?? []).entries()) {
        const { type, objectId, amount } = objective;
        if (!integer(objectId) || !integer(amount)) continue;
        const index = offset + 1;
        const observed = progress[[id, index, type, objectId, amount].join(":")];
        let entity;
        if (type === "monster" || type === "talkTo") entity = objectId;
        if (type === "gameObject") entity = -objectId;
        const related = type === "item" ? drops.get(String(objectId)) : sightings[entity];
        const cells = new Map(related);
        for (const [cell, point] of observed ?? []) cells.set(cell, point);
        if (!cells.size) continue;
        (objectiveRows[id] ??= []).push([index, type, amount, objectId, [...cells.values()]]);
    }
}
const lines = [
    "-- Generated by release/Import-QuestDB.mjs.",
    "-- Observations from Efficient Games (https://efficient.games), CC BY 4.0.",
    `-- Source revision ${revision}. Quest titles are game identifiers.`,
    "local _, addon = ...",
    "addon.questDB = {}",
    ...section("quests", questRows, row => `{${row.join(", ")}}`),
    ...section("entities", included, entity => `{${entity.side}, {${[...entity.places.values()]
        .map(pos => `{${pos}}`).join(", ")}}}`),
    ...section("objectives", objectiveRows, rows => `{${rows.map(([index, type, amount, entity, points]) =>
        `{${index}, ${quote(type)}, ${amount}, ${entity}, {${points.map(pos => `{${pos}}`).join(", ")}}}`).join(", ")}}`),
    "",
];
await writeFile(new URL("../QuestDB.lua", import.meta.url), lines.join("\n"), "utf8");
console.log(`${Object.keys(questRows).length} quests, ${Object.keys(locations).length} with observed endpoints, ${Object.keys(objectiveRows).length} with observed objectives.`);
