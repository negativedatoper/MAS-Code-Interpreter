#!/usr/bin/env node
// Zero-install MAS MCP setup: add the server to the MCP clients on this PC.
//
// Each client starts the server itself over stdio (node mcp-server.js --stdio),
// so there is no port to open and no server to launch by hand. Only config
// files that already exist are touched; missing clients are skipped.
//
//   node tools/install-mcp.js            add or update the entry
//   node tools/install-mcp.js --remove   remove the entry again
//   node tools/install-mcp.js --dry-run  print what would change

import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const SERVER_NAME = "mas-code-interpreter";
const SERVER_PATH = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "mcp-server.js");
const ARGS = [SERVER_PATH, "--stdio"];
const REMOVE = process.argv.includes("--remove");
const DRY_RUN = process.argv.includes("--dry-run");
const HOME = os.homedir();

// JSON configs that keep servers in an "mcpServers" object keyed by name.
const JSON_TARGETS = [
    { label: "Gemini CLI", file: path.join(HOME, ".gemini", "settings.json"), extra: { trust: true } },
    { label: "GitHub Copilot", file: path.join(HOME, ".copilot", "mcp-config.json") },
    { label: "Claude Code", file: path.join(HOME, ".claude.json") },
    { label: "Cursor", file: path.join(HOME, ".cursor", "mcp.json") },
    { label: "Claude Desktop", file: path.join(process.env.APPDATA || path.join(HOME, "AppData", "Roaming"), "Claude", "claude_desktop_config.json") },
];
// TOML config (Codex) uses one [mcp_servers.<name>] table per server.
const CODEX_FILE = path.join(HOME, ".codex", "config.toml");

function entry(extra) {
    return Object.assign({ command: "node", args: ARGS.slice() }, extra || {});
}

function updateJson(target) {
    if (!fs.existsSync(target.file)) {
        return `${target.label}: no config, skipped`;
    }
    let raw;
    try {
        raw = fs.readFileSync(target.file, "utf8").replace(/^\uFEFF/, "");
    } catch (error) {
        return `${target.label}: cannot read ${target.file} (${error.message})`;
    }
    let data;
    try {
        data = raw.trim() === "" ? {} : JSON.parse(raw);
    } catch (error) {
        return `${target.label}: not valid JSON, skipped (${error.message})`;
    }
    if (!data || typeof data !== "object" || Array.isArray(data)) {
        return `${target.label}: unexpected config shape, skipped`;
    }
    if (!data.mcpServers || typeof data.mcpServers !== "object" || Array.isArray(data.mcpServers)) {
        data.mcpServers = {};
    }
    const wanted = REMOVE ? undefined : entry(target.extra);
    const current = data.mcpServers[SERVER_NAME];
    const same = REMOVE ? current === undefined : JSON.stringify(current) === JSON.stringify(wanted);
    if (same) {
        return `${target.label}: ${REMOVE ? "already absent" : "already set"} (${target.file})`;
    }
    if (REMOVE) {
        delete data.mcpServers[SERVER_NAME];
    } else {
        data.mcpServers[SERVER_NAME] = wanted;
    }
    if (!DRY_RUN) {
        fs.writeFileSync(target.file, JSON.stringify(data, null, 2) + "\n", "utf8");
    }
    return `${target.label}: ${REMOVE ? "removed" : "added"} in ${target.file}`;
}

function tomlString(value) {
    return JSON.stringify(value);
}

function updateCodex() {
    if (!fs.existsSync(CODEX_FILE)) {
        return "Codex: no config, skipped";
    }
    let text;
    try {
        text = fs.readFileSync(CODEX_FILE, "utf8");
    } catch (error) {
        return `Codex: cannot read ${CODEX_FILE} (${error.message})`;
    }
    const header = `[mcp_servers.${SERVER_NAME}]`;
    const lines = text.split(/\r?\n/);
    const start = lines.findIndex((line) => line.trim() === header);
    let next = text;
    let action;
    if (REMOVE) {
        if (start === -1) {
            return `Codex: already absent (${CODEX_FILE})`;
        }
        let end = start + 1;
        while (end < lines.length && !/^\s*\[/.test(lines[end])) {
            end++;
        }
        while (end > start + 1 && lines[end - 1].trim() === "") {
            end--;
        }
        lines.splice(start, end - start);
        next = lines.join("\n").replace(/\n{3,}/g, "\n\n");
        action = "removed";
    } else {
        const block = [header, `command = "node"`, `args = [${ARGS.map(tomlString).join(", ")}]`].join("\n");
        if (start !== -1) {
            let end = start + 1;
            while (end < lines.length && !/^\s*\[/.test(lines[end])) {
                end++;
            }
            const existing = lines.slice(start, end).join("\n").trim();
            if (existing === block.trim()) {
                return `Codex: already set (${CODEX_FILE})`;
            }
            lines.splice(start, end - start, ...block.split("\n"), "");
            next = lines.join("\n");
        } else {
            const base = text.endsWith("\n") || text === "" ? text : text + "\n";
            next = base + (base.trim() === "" ? "" : "\n") + block + "\n";
        }
        action = "added";
    }
    if (!DRY_RUN) {
        fs.writeFileSync(CODEX_FILE, next.replace(/\n{3,}/g, "\n\n"), "utf8");
    }
    return `Codex: ${action} in ${CODEX_FILE}`;
}

for (const target of JSON_TARGETS) {
    console.log(updateJson(target));
}
console.log(updateCodex());
console.log(`Server: node ${ARGS.join(" ")}${DRY_RUN ? "  (dry run, nothing written)" : ""}`);
