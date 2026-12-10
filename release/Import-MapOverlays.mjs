import { writeFile } from "node:fs/promises";

const build = "1.60.1.71346";

async function table(name) {
    const response = await fetch(`https://wago.tools/db2/${name}/csv?build=${build}`);
    if (!response.ok) throw new Error(`${name}: HTTP ${response.status}`);
    const [header, ...lines] = (await response.text()).trim().split(/\r?\n/);
    const columns = header.split(",");
    if (columns[0] !== "ID") throw new Error(`Invalid DB2 data for ${name}`);
    return lines.map(line => {
        const values = line.split(",");
        if (values.length !== columns.length || values.some(value => !/^-?\d+$/.test(value))) {
            throw new Error(`Invalid numeric record in ${name}`);
        }
        return Object.fromEntries(columns.map((column, index) => [column, Number(values[index])]));
    });
}

const [overlays, tiles, mapArts] = await Promise.all([
    table("WorldMapOverlay"),
    table("WorldMapOverlayTile"),
    table("UiMapXMapArt"),
]);
const visibleArts = new Set(mapArts.map(row => row.UiMapArtID));
const tilesByOverlay = new Map();
for (const tile of tiles) {
    if (tile.LayerIndex !== 0 || tile.FileDataID <= 0) continue;
    const list = tilesByOverlay.get(tile.WorldMapOverlayID) ?? [];
    list.push(tile);
    tilesByOverlay.set(tile.WorldMapOverlayID, list);
}
const arts = new Map();
for (const overlay of overlays) {
    const { ID, UiMapArtID, TextureWidth, TextureHeight, OffsetX, OffsetY, PlayerConditionID } = overlay;
    const files = tilesByOverlay.get(ID);
    if (!visibleArts.has(UiMapArtID) || PlayerConditionID || !files?.length
        || TextureWidth <= 0 || TextureHeight <= 0) continue;
    files.sort((a, b) => a.RowIndex - b.RowIndex || a.ColIndex - b.ColIndex);
    const line = `        {${TextureWidth}, ${TextureHeight}, ${OffsetX}, ${OffsetY}, {${files.map(tile => tile.FileDataID).join(", ")}}},`;
    const list = arts.get(UiMapArtID) ?? [];
    list.push(line);
    arts.set(UiMapArtID, list);
}
const lua = [
    "-- Created by release/Import-MapOverlays.mjs.",
    `-- Game client build ${build}. References to installed game textures.`,
    "local _, addon = ...",
    "addon.mapOverlays = {",
    ...[...arts].sort(([a], [b]) => a - b).flatMap(([id, rows]) => [`    [${id}] = {`, ...rows, "    },"]),
    "}",
    "",
].join("\n");
await writeFile(new URL("../MapOverlays.lua", import.meta.url), lua);
console.log(`${arts.size} map arts with ${[...arts.values()].reduce((total, rows) => total + rows.length, 0)} terrain overlays.`);
