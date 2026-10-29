import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";
import { readFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const ART_PATH = join(homedir(), ".pi", "header-art.ans");

function loadArt(): string[] | undefined {
	try {
		const content = readFileSync(ART_PATH, "utf-8");
		return content.replace(/\r\n/g, "\n").split("\n");
	} catch {
		return undefined;
	}
}

const ANSI_RE = /\x1b\[[0-9;]*m/g;

function trimTrailingWhitespace(line: string): string {
	const plain = line.replace(ANSI_RE, "");
	const contentWidth = plain.replace(/\s+$/, "").length;
	return contentWidth === plain.length ? line : truncateToWidth(line, contentWidth, "");
}

function centerBlock(lines: string[], width: number): string[] {
	const trimmed = lines.map(trimTrailingWhitespace);
	const maxWidth = Math.max(0, ...trimmed.map(visibleWidth));
	if (maxWidth >= width) {
		return trimmed.map((line) => truncateToWidth(line, width, ""));
	}
	const leftPad = " ".repeat(Math.floor((width - maxWidth) / 2));
	return trimmed.map((line) => leftPad + line);
}

export default function (pi: ExtensionAPI) {
	pi.on("session_start", async (_event, ctx) => {
		if (!ctx.hasUI || (ctx.mode !== "tui" && ctx.mode !== undefined)) return;

		const art = loadArt();
		if (!art) return;

		ctx.ui.setHeader((_tui, _theme) => ({
			render(width: number): string[] {
				return ["", ...centerBlock(art, width), ""];
			},
			invalidate() {},
		}));
	});

	pi.on("session_shutdown", async (_event, ctx) => {
		if (ctx.hasUI) ctx.ui.setHeader(undefined);
	});
}
