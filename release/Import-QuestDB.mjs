import { writeFile } from "node:fs/promises";

const revision = "4b50025901f5978b3316423de0987830645e38ad";
const root = `https://raw.githubusercontent.com/JIVESCORP/eg-link-output-wowf/${revision}/data/wowf`;
const builds = ["1.60.1.71309", "1.60.1.71346", "1.60.1.71427"];
const historicalBuilds = ["1.60.1.70790", "1.60.1.70840", "1.60.1.70862", "1.60.1.70888", "1.60.1.70938", "1.60.1.70959", "1.60.1.71037", "1.60.1.71091", "1.60.1.71139"];
const quests = {}, entities = {}, farms = {};
const sightings = {}, drops = new Map(), progress = {}, displays = {};
const samples = new Map();
const sources = {}, names = {};
const sides = {Alliance: 1, Horde: 2};
const farmMaterials = [2589, 2592, 4306, 4338, 14047, 7067, 7068, 7070, 7079, 7080, 7082];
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

async function loadBuild(build) {
    return Promise.all(
        ["quests.enUS", "npcs", "creatures", "objectives", "loot", "creature_details.enUS", "object_details.enUS"].map(async file => {
        const response = await fetch(`${root}/${build}/${file}.json`);
            if (response.status === 404 && file.endsWith("_details.enUS")) return {};
        if (!response.ok) throw new Error(`${file} for ${build}: HTTP ${response.status}`);
        const json = await response.json();
            if (json.meta?.license !== "CC BY 4.0" || json.meta.schemaVersion !== 1) {
                throw new Error(`Unexpected license or schema for ${file}`);
            }
        return json;
    }));
}

function matchesQuest(id, snapshot) {
    return quests[id]?.title && quests[id].title === snapshot[id]?.title;
}

function addFarm(source, entry, creatures) {
    const npc = /^npc:(\d+)\|/.exec(source)?.[1];
    const creature = npc && creatures[npc];
    if (!creature?.name || !(creature.deaths >= 8) || creature.classifications?.length !== 1
        || creature.classifications[0] !== "normal") return;
    const levels = Object.keys(creature.levels ?? {}).map(Number).filter(integer);
    if (!levels.length || Math.max(...levels) - Math.min(...levels) > 5) return;
    let side = 0;
    for (const [faction, bit] of Object.entries(sides)) {
        const reactions = creature.reactions?.[faction];
        if (reactions?.length && reactions.every(value => value >= 1 && value <= 3)) side |= bit;
    }
    if (!side) return;
    const material = farmMaterials.filter(id => entry.items?.[id]?.drops >= 3)
        .sort((a, b) => entry.items[b].drops - entry.items[a].drops)[0];
    if (!material) return;
    const points = new Map();
    addPositions(points, entry.positions);
    // Keep a compact cluster of distinct loot locations, rather than a single kill.
    for (const [map, x, y] of points.values()) {
        if (map < 1411 || map > 1452) continue;
        const cluster = [...points.values()].filter(([m, a, b]) =>
            m === map && Math.hypot(a - x, b - y) <= 850);
        if (cluster.length < 3) continue;
        const key = `${npc}:${map}`;
        if (farms[key]?.count >= cluster.length) continue;
        const average = index => Math.round(cluster.reduce((sum, point) => sum + point[index], 0) / cluster.length);
        farms[key] = {count: cluster.length, row: [
            map, average(1), average(2), Math.min(...levels), Math.max(...levels),
            quote(creature.name), material, Number(npc), side,
        ]};
    }
}

const recent = await Promise.all(builds.map(loadBuild));
for (const [catalog] of recent) Object.assign(quests, catalog.quests);
for (const build of [...builds].reverse().concat([...historicalBuilds].reverse())) {
    const [questFile, npcFile, creatures, objectives, loot, details, objects] = recent[builds.indexOf(build)] ?? await loadBuild(build);
    for (const [id, creature] of Object.entries(details.creatures ?? {})) {
        if (displays[id]) continue;
        const display = (creature.displays ?? []).filter(entry => integer(entry.displayId))
            .sort((a, b) => (b.probability ?? 0) - (a.probability ?? 0))[0];
        if (display) displays[id] = display.displayId;
    }
    for (const [id, entry] of Object.entries(creatures.creatures)) {
        addPositions(sightings[id] ??= new Map(), entry.positions);
    }
    for (const [id, entry] of Object.entries(npcFile.objects ?? {})) {
        addPositions(sightings[-Number(id)] ??= new Map(), entry.positions);
    }
    for (const [id, entries] of Object.entries(objectives.quests)) {
        if (!matchesQuest(id, questFile.quests)) continue;
        for (const [index, entry] of Object.entries(entries)) {
            const objective = questFile.quests[id]?.objectives?.[Number(index) - 1];
            if (!objective || objective.type !== entry.type || objective.amount !== entry.required) continue;
            const key = [id, index, objective.type, objective.objectId, objective.amount].join(":");
            addPositions(progress[key] ??= new Map(), entry.positions);
        }
    }
    for (const [source, entry] of Object.entries(loot.sources)) {
        if (!/^(npc|object):\d+\|/.test(source)) continue;
        addFarm(source, entry, creatures.creatures);
        const [kind, rawId] = source.split("|")[0].split(":");
        const actor = (kind === "npc" ? 1 : -1) * Number(rawId);
        if (!Number.isSafeInteger(actor) || !actor) continue;
        const name = (actor > 0 ? creatures.creatures[rawId] : objects.objects?.[rawId])?.name;
        if (name) names[actor] ??= name;
        for (const [item, record] of Object.entries(entry.items ?? {})) {
            if (record.drops > 0) {
                const keys = Object.entries(entry.quests ?? {})
                    .filter(([id, q]) => q.items?.[item]?.drops > 0 && (!questFile.quests[id] || matchesQuest(id, questFile.quests))
                        && quests[id]?.objectives?.some(o => o.type === "item" && String(o.objectId) === item))
                    .map(([id]) => id + ":" + item);
                if (!keys.length) continue;
                for (const key of keys) {
                    const q = entry.quests[key.split(":")[0]];
                    const hits = q.items[item].drops;
                    if (actor < 0 || !source.endsWith("|quest") || !integer(q.windows) || !integer(hits) || hits > q.windows) continue;
                    const sampleKey = key + ":" + actor;
                    const counts = samples.get(sampleKey) ?? [0, 0];
                    counts[0] += hits;
                    counts[1] += q.windows;
                    samples.set(sampleKey, counts);
                }
                const cells = new Map();
                addPositions(cells, entry.positions);
                for (const key of keys) for (const [cell, point] of cells) {
                    if (!drops.has(key)) drops.set(key, new Map());
                    const bucket = drops.get(key);
                    if (!bucket.has(cell)) bucket.set(cell, new Map());
                    bucket.get(cell).set(actor, point);
                }
            }
        }
    }
    for (const [kind, sign] of [["npcs", 1], ["objects", -1]]) {
        for (const [id, npc] of Object.entries(npcFile[kind])) {
            if (!integer(Number(id))) throw new Error(`Invalid entity ID: ${id}`);
            const offers = Object.keys(npc.offers ?? {}).filter(quest => matchesQuest(quest, questFile.quests));
            const takes = Object.keys(npc.takes ?? {}).filter(quest => matchesQuest(quest, questFile.quests));
            if (!offers.length && !takes.length) continue;
            const key = sign * Number(id);
            const entity = entities[key] ??= {side: 0, places: new Map(), offers: {}, takes: {}};
            entity.side |= sides[npc.side] ?? 0;
            for (const pos of npc.positions ?? []) {
                if (!integer(pos.uiMap) || !(pos.mapX > 0 && pos.mapX <= 1 && pos.mapY > 0 && pos.mapY <= 1)) continue;
                const point = [pos.uiMap, Math.round(pos.mapX * 10000), Math.round(pos.mapY * 10000)];
                const cell = `${point[0]}:${Math.round(point[1] / 100)}:${Math.round(point[2] / 100)}`;
                if (!entity.places.has(cell)) entity.places.set(cell, point);
            }
            for (const quest of offers) entity.offers[quest] = true;
            for (const quest of takes) entity.takes[quest] = true;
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
const questRows = {}, instanceTags = {};
for (const [id, quest] of Object.entries(quests)) {
    if (!integer(Number(id))) throw new Error(`Invalid quest ID: ${id}`);
    if (!integer(quest.level) || !integer(quest.minLevel)) continue;
    const races = /^[a-f0-9]+$/i.test(quest.raceMask ?? "") ? parseInt(quest.raceMask.slice(-2), 16) : 0;
    if ([62, 81, 85, 88, 89].includes(quest.questInfoId)) instanceTags[id] = quest.questInfoId;
    const group = instanceTags[id] || [1, 21, 41, 83, 98].includes(quest.questInfoId);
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
        const related = type === "item" ? drops.get(id + ":" + objectId) : sightings[entity];
        const cells = new Map(type === "item" ? undefined : related);
        if (type === "item") {
            for (const [cell, actors] of related ?? []) {
                const [actor, point] = actors.entries().next().value;
                if (actors.size === 1 && names[actor]) {
                    sources[actor] = names[actor];
                    const sample = samples.get(id + ":" + objectId + ":" + actor);
                    cells.set(cell, [...point, actor, ...(sample?.[1] >= 10 ? sample : [])]);
                } else if (observed?.has(cell)) cells.set(cell, observed.get(cell));
            }
        }
        for (const [cell, point] of observed ?? []) {
            if (type !== "item" || !cells.has(cell)) cells.set(cell, point);
        }
        if (!cells.size && type !== "item") continue;
        (objectiveRows[id] ??= []).push([index, type, amount, objectId, [...cells.values()]]);
    }
}
const modelIDs = new Set(Object.keys(included).filter(id => Number(id) > 0));
for (const {row} of Object.values(farms)) modelIDs.add(String(row[7]));
for (const rows of Object.values(objectiveRows)) {
    for (const [, type, , id] of rows) {
        if (type === "monster" || type === "talkTo") modelIDs.add(String(id));
    }
}
for (const key of Object.keys(sources)) if (+key > 0) modelIDs.add(key);
const models = Object.fromEntries([...modelIDs].filter(id => displays[id]).map(id => [id, displays[id]]));
const lines = [
    "-- Generated by release/Import-QuestDB.mjs.",
    "-- Observations from Efficient Games (https://efficient.games), CC BY 4.0.",
    `-- Source revision ${revision}. Observations: ${[...historicalBuilds, ...builds].join(", ")}.`,
    "local _, addon = ...",
    "addon.questDB = {}",
    ...section("instanceTags", instanceTags, String),
    ...section("quests", questRows, row => `{${row.join(", ")}}`),
    ...section("entities", included, entity => `{${entity.side}, {${[...entity.places.values()]
        .map(pos => `{${pos}}`).join(", ")}}}`),
    ...section("objectives", objectiveRows, rows => `{${rows.map(([index, type, amount, entity, points]) =>
        `{${index}, ${quote(type)}, ${amount}, ${entity}, {${points.map(pos => `{${pos}}`).join(", ")}}}`).join(", ")}}`),
    ...section("lootSources", sources, quote),
    ...section("models", models, id => id),
    "addon.questDB.farms = {",
    ...Object.values(farms).map(({row}) => `    {${row.join(", ")}},`),
    "}",
    "",
];
await writeFile(new URL("../QuestDB.lua", import.meta.url), lines.join("\n"), "utf8");
const withStarts = Object.values(questRows).filter(row => row[5] !== "{}").length;
const withTurnIns = Object.values(questRows).filter(row => row[6] !== "{}").length;
const withEndpoints = Object.values(questRows).filter(row => row[5] !== "{}" || row[6] !== "{}").length;
console.log(`${Object.keys(questRows).length} quests, ${withEndpoints} with endpoints (${withStarts} starts, ${withTurnIns} turn-ins), ${Object.keys(objectiveRows).length} with objectives, ${Object.keys(farms).length} farm clusters.`);
if (process.argv.includes("--coverage")) {
    const zones = new Map(), missing = new Map();
    const countPoint = (kind, id, [map]) => {
        if (!zones.has(map)) zones.set(map, {starts: new Set(), turnIns: new Set(), objectives: new Set(), farms: new Set()});
        zones.get(map)[kind].add(id);
    };
    for (const [id, row] of Object.entries(questRows)) {
        const [starts, turnIns] = locations[id] ?? [[], []];
        for (const entity of starts) for (const point of included[entity].places.values()) countPoint("starts", id, point);
        for (const entity of turnIns) for (const point of included[entity].places.values()) countPoint("turnIns", id, point);
        for (const [index, objective] of (quests[id].objectives ?? []).entries()) {
            const found = objectiveRows[id]?.find(located => located[0] === index + 1);
            if (found?.[4].length) for (const point of found[4]) countPoint("objectives", id, point);
            else missing.set(objective.type, (missing.get(objective.type) ?? 0) + 1);
        }
    }
    for (const [id, {row}] of Object.entries(farms)) countPoint("farms", id, row);
    console.table(Object.fromEntries([...zones].sort(([a], [b]) => a - b).map(([map, records]) =>
        [map, Object.fromEntries(Object.entries(records).map(([kind, ids]) => [kind, ids.size]))])));
    console.log("Objective records without a point, by type:", Object.fromEntries(missing));
}
