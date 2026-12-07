"use strict";

figma.showUI(__html__);
figma.ui.resize(860, 720);

const TAGS = [
    "GROUP",
    "IGNORE",
    "TEXT",
    "TYPE_IMAGE",
    "TYPE_BUTTON",
    "TYPE_FRAME",
    "TYPE_SCROLLING_FRAME",
];

function splitNameAndTags(rawName) {
    const parts = rawName.split("@");
    const baseName = (parts.shift() || "").trim();
    const tags = parts
        .map((part) => part.trim())
        .filter((tag) => tag.length > 0);

    return { baseName, tags };
}

function composeName(baseName, tags) {
    if (tags.length === 0) {
        return baseName;
    }

    return `${baseName}@${tags.join("@")}`;
}

function hasTag(nodeName, tag) {
    const { tags } = splitNameAndTags(nodeName);
    return tags.includes(tag);
}

function safeNumber(value, fallback = 0) {
    if (typeof value === "number" && Number.isFinite(value)) {
        return value;
    }

    return fallback;
}

function normalizedFontNameForNode(node) {
    if (node.type !== "TEXT") {
        return null;
    }

    let fontName = node.fontName;

    if (fontName === figma.mixed) {
        if (typeof node.characters === "string" && node.characters.length > 0) {
            try {
                fontName = node.getRangeFontName(0, 1);
            } catch (_error) {
                fontName = null;
            }
        } else {
            fontName = null;
        }
    }

    if (!fontName || typeof fontName !== "object") {
        return null;
    }

    if (typeof fontName.family !== "string") {
        return null;
    }

    return {
        family: fontName.family,
        style: typeof fontName.style === "string" ? fontName.style : "Regular",
    };
}

function textPropsForNode(node) {
    if (node.type !== "TEXT") {
        return null;
    }

    return {
        characters: node.characters,
        textAlignHorizontal: node.textAlignHorizontal,
        textAlignVertical: node.textAlignVertical,
        textAutoResize: node.textAutoResize,
        fontSize: typeof node.fontSize === "number" ? node.fontSize : 14,
        fontName: normalizedFontNameForNode(node),
        lineHeight: node.lineHeight,
        letterSpacing: node.letterSpacing,
    };
}

function autoLayoutPropsForNode(node) {
    if (!("layoutMode" in node)) {
        return null;
    }

    // Free form (no auto layout) still exposes leftover itemSpacing in Figma's UI/API.
    // Exporting that breaks Roblox layout (e.g. huge negative gaps).
    if (node.layoutMode === "NONE") {
        return null;
    }

    return {
        layoutMode: node.layoutMode,
        layoutWrap: node.layoutWrap,
        primaryAxisSizingMode: node.primaryAxisSizingMode,
        counterAxisSizingMode: node.counterAxisSizingMode,
        primaryAxisAlignItems: node.primaryAxisAlignItems,
        counterAxisAlignItems: node.counterAxisAlignItems,
        itemSpacing: safeNumber(node.itemSpacing, 0),
        paddingTop: safeNumber(node.paddingTop, 0),
        paddingBottom: safeNumber(node.paddingBottom, 0),
        paddingLeft: safeNumber(node.paddingLeft, 0),
        paddingRight: safeNumber(node.paddingRight, 0),
    };
}

function cornerRadiiForNode(node) {
    const fallback = safeNumber(node.cornerRadius, 0);

    if (
        "topLeftRadius" in node ||
        "topRightRadius" in node ||
        "bottomRightRadius" in node ||
        "bottomLeftRadius" in node
    ) {
        return {
            topLeft: safeNumber(node.topLeftRadius, fallback),
            topRight: safeNumber(node.topRightRadius, fallback),
            bottomRight: safeNumber(node.bottomRightRadius, fallback),
            bottomLeft: safeNumber(node.bottomLeftRadius, fallback),
        };
    }

    if (Array.isArray(node.rectangleCornerRadii) && node.rectangleCornerRadii.length >= 4) {
        return {
            topLeft: safeNumber(node.rectangleCornerRadii[0], fallback),
            topRight: safeNumber(node.rectangleCornerRadii[1], fallback),
            bottomRight: safeNumber(node.rectangleCornerRadii[2], fallback),
            bottomLeft: safeNumber(node.rectangleCornerRadii[3], fallback),
        };
    }

    return {
        topLeft: fallback,
        topRight: fallback,
        bottomRight: fallback,
        bottomLeft: fallback,
    };
}

function relativeTransformForNode(node) {
    if (!("relativeTransform" in node)) {
        return null;
    }

    const matrix = node.relativeTransform;

    if (!Array.isArray(matrix) || matrix.length < 2) {
        return null;
    }

    const row1 = Array.isArray(matrix[0]) ? matrix[0] : [];
    const row2 = Array.isArray(matrix[1]) ? matrix[1] : [];

    return [
        [
            safeNumber(row1[0], 1),
            safeNumber(row1[1], 0),
            safeNumber(row1[2], safeNumber(node.x, 0)),
        ],
        [
            safeNumber(row2[0], 0),
            safeNumber(row2[1], 1),
            safeNumber(row2[2], safeNumber(node.y, 0)),
        ],
    ];
}

async function readNode(node) {
    if (!("opacity" in node || "fills" in node || "children" in node)) {
        return null;
    }

    if (hasTag(node.name, "IGNORE")) {
        return null;
    }

    const exportData = {
        id: node.id,
        type: node.type,
        name: node.name,
        visible: node.visible,
        width: safeNumber(node.width, 0),
        height: safeNumber(node.height, 0),
        x: safeNumber(node.x, 0),
        y: safeNumber(node.y, 0),
        relativeTransform: relativeTransformForNode(node),
        strokeWeight: safeNumber(node.strokeWeight, 0),
        opacity: safeNumber(node.opacity, 1),
        rotation: safeNumber(node.rotation, 0),
        clipsContent: typeof node.clipsContent === "boolean" ? node.clipsContent : false,
        fills: "fills" in node ? node.fills : [],
        strokes: "strokes" in node ? node.strokes : [],
        effects: "effects" in node ? node.effects : [],
        cornerRadius: safeNumber(node.cornerRadius, 0),
        cornerRadii: cornerRadiiForNode(node),
        text: textPropsForNode(node),
        autoLayout: autoLayoutPropsForNode(node),
        children: [],
    };

    // When corners differ, Figma reports cornerRadius as mixed (not a number).
    // Prefer the max of the per-corner values so consumers still see a radius.
    exportData.cornerRadius = Math.max(
        exportData.cornerRadii.topLeft,
        exportData.cornerRadii.topRight,
        exportData.cornerRadii.bottomRight,
        exportData.cornerRadii.bottomLeft
    );

    if ("children" in node) {
        for (const child of node.children) {
            const childExportData = await readNode(child);
            if (childExportData) {
                exportData.children.push(childExportData);
            }
        }
    }

    return exportData;
}

async function exportSelection() {
    const selectedRoots = figma.currentPage.selection;

    if (selectedRoots.length === 0) {
        throw new Error("Select at least one node (full UI or a child subtree) before exporting.");
    }

    const nodes = [];
    for (const root of selectedRoots) {
        const exported = await readNode(root);
        if (exported) {
            nodes.push(exported);
        }
    }

    return {
        meta: {
            plugin: "roblox-figma-importer-assistant",
            schemaVersion: 2,
        },
        nodes,
    };
}

function tagSelection(tag, action) {
    if (!TAGS.includes(tag)) {
        throw new Error(`Unsupported tag: ${tag}`);
    }

    const selection = figma.currentPage.selection;
    if (selection.length === 0) {
        throw new Error("Select at least one node first.");
    }

    let changed = 0;

    for (const node of selection) {
        if (typeof node.name !== "string") {
            continue;
        }

        const { baseName, tags } = splitNameAndTags(node.name);
        const set = new Set(tags);

        if (action === "add") {
            set.add(tag);
        } else {
            set.delete(tag);
        }

        const nextName = composeName(baseName, [...set]);
        if (nextName !== node.name) {
            node.name = nextName;
            changed += 1;
        }
    }

    return changed;
}

figma.ui.onmessage = async (message) => {
    try {
        if (!message || typeof message !== "object") {
            return;
        }

        if (message.type === "export") {
            const payload = await exportSelection();
            const payloadString = JSON.stringify(payload, null, 2);

            figma.ui.postMessage({
                type: "exportResult",
                payload: payloadString,
                nodeCount: payload.nodes.length,
            });
            return;
        }

        if (message.type === "tag") {
            const changed = tagSelection(message.tag, message.action);

            figma.ui.postMessage({
                type: "tagResult",
                message: `Updated ${changed} selected node(s).`,
            });
            return;
        }
    } catch (error) {
        figma.ui.postMessage({
            type: "error",
            message: error instanceof Error ? error.message : "Unexpected plugin error.",
        });
    }
};
