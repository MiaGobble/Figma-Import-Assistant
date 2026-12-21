"use strict";

figma.showUI(__html__);
figma.ui.resize(860, 820);

const TAG_DEFS = [
    { id: "GROUP", description: "Export as a Frame container and skip exporting children." },
    { id: "IGNORE", description: "Skip this layer in the export tree and hide it in parent image exports." },
    { id: "TEXTURE", description: "Skip this layer in the export tree, but keep it visible in parent image exports." },
    { id: "INDEPENDENT", description: "Still exports as its own instance, but is hidden when a parent is auto-exported as an image." },
    { id: "FIT", description: "On ImageLabel / ImageButton imports, use ScaleType Fit instead of Stretch." },
    { id: "NO_CLIP", description: "Force ClipsDescendants off when imported. Overrides Clip Frames." },
    { id: "TEXT", description: "Force export as a TextLabel." },
    { id: "TYPE_IMAGE", description: "Force export as an ImageLabel." },
    { id: "TYPE_BUTTON", description: "Force export as an ImageButton." },
    { id: "TYPE_FRAME", description: "Force export as a Frame." },
    { id: "TYPE_SCROLLING_FRAME", description: "Force export as a ScrollingFrame." },
];
const TAG_IDS = TAG_DEFS.map((tag) => tag.id);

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

// PNG export includes effects. absoluteRenderBounds is the real bitmap size;
// absoluteBoundingBox is the content box. Inset = content origin within the PNG.
function renderBoundsForNode(node) {
    if (!node || !("absoluteRenderBounds" in node) || !node.absoluteRenderBounds) {
        return null;
    }

    const render = node.absoluteRenderBounds;
    const box = node.absoluteBoundingBox;
    const width = safeNumber(render.width, 0);
    const height = safeNumber(render.height, 0);

    if (width <= 0 || height <= 0) {
        return null;
    }

    let insetX = 0;
    let insetY = 0;

    if (box) {
        insetX = safeNumber(box.x, 0) - safeNumber(render.x, 0);
        insetY = safeNumber(box.y, 0) - safeNumber(render.y, 0);
    }

    return {
        width,
        height,
        insetX,
        insetY,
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

function shouldOmitFromExportTree(nodeName) {
    // IGNORE / TEXTURE: no Roblox instance. TEXTURE still paints into ancestor PNGs.
    return hasTag(nodeName, "IGNORE") || hasTag(nodeName, "TEXTURE");
}

function shouldHideInAncestorImageExport(nodeName) {
    // Hide from a parent's baked image. TEXTURE stays visible; IGNORE / INDEPENDENT do not.
    return hasTag(nodeName, "IGNORE") || hasTag(nodeName, "INDEPENDENT");
}

function collectImageExportHideTargets(rootSceneNode) {
    const hidden = [];

    const visit = (node, isRoot) => {
        if (!node) {
            return;
        }

        if (
            !isRoot &&
            typeof node.name === "string" &&
            shouldHideInAncestorImageExport(node.name) &&
            "visible" in node
        ) {
            hidden.push({
                node,
                visible: node.visible,
            });
            node.visible = false;
        }

        if ("children" in node && Array.isArray(node.children)) {
            for (const child of node.children) {
                visit(child, false);
            }
        }
    };

    visit(rootSceneNode, true);
    return hidden;
}

function restoreHiddenNodes(hidden) {
    for (const entry of hidden) {
        try {
            entry.node.visible = entry.visible;
        } catch (_error) {
            // Node may have been removed mid-export.
        }
    }
}

function isVectorShapeType(rawType) {
    const raw = String(rawType || "").toUpperCase();

    return (
        raw === "RECTANGLE" ||
        raw === "ELLIPSE" ||
        raw === "VECTOR" ||
        raw === "BOOLEAN_OPERATION" ||
        raw === "STAR" ||
        raw === "LINE" ||
        raw === "POLYGON"
    );
}

// Keep x/y/rotation and relativeTransform in sync for vector shapes (no size changes).
function normalizeVectorShapeExport(exportData) {
    exportData.vectorShape = true;

    const rt = exportData.relativeTransform;
    let x = safeNumber(exportData.x, 0);
    let y = safeNumber(exportData.y, 0);
    let rotationDeg = safeNumber(exportData.rotation, 0);

    if (Array.isArray(rt) && rt.length >= 2 && Array.isArray(rt[0]) && Array.isArray(rt[1])) {
        x = safeNumber(rt[0][2], x);
        y = safeNumber(rt[1][2], y);

        const a = safeNumber(rt[0][0], 1);
        const b = safeNumber(rt[1][0], 0);
        rotationDeg = (Math.atan2(b, a) * 180) / Math.PI;
    }

    const rad = (rotationDeg * Math.PI) / 180;
    const cos = Math.cos(rad);
    const sin = Math.sin(rad);

    exportData.x = x;
    exportData.y = y;
    exportData.rotation = rotationDeg;
    exportData.relativeTransform = [
        [cos, -sin, x],
        [sin, cos, y],
    ];
}

async function exportSceneNodePng(sceneNode) {
    const hidden = collectImageExportHideTargets(sceneNode);

    try {
        // Measure after hide-targets so bounds match the PNG that exportAsync emits.
        const bounds = renderBoundsForNode(sceneNode);
        const bytes = await sceneNode.exportAsync({ format: "PNG" });
        return { bytes, bounds };
    } finally {
        restoreHiddenNodes(hidden);
    }
}

async function readNode(node) {
    if (!("opacity" in node || "fills" in node || "children" in node)) {
        return null;
    }

    if (shouldOmitFromExportTree(node.name)) {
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
        strokeAlign: typeof node.strokeAlign === "string" ? node.strokeAlign : "CENTER",
        opacity: safeNumber(node.opacity, 1),
        rotation: safeNumber(node.rotation, 0),
        clipsContent: typeof node.clipsContent === "boolean" ? node.clipsContent : false,
        overflowDirection: typeof node.overflowDirection === "string" ? node.overflowDirection : "NONE",
        fills: "fills" in node ? node.fills : [],
        strokes: "strokes" in node ? node.strokes : [],
        effects: "effects" in node ? node.effects : [],
        cornerRadius: safeNumber(node.cornerRadius, 0),
        cornerRadii: cornerRadiiForNode(node),
        text: textPropsForNode(node),
        autoLayout: autoLayoutPropsForNode(node),
        renderBounds: renderBoundsForNode(node),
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

    if (isVectorShapeType(node.type)) {
        normalizeVectorShapeExport(exportData);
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
            schemaVersion: 3,
        },
        nodes,
    };
}

function getActionsFromName(name) {
    const parts = String(name || "").split("@");
    const actions = {};

    for (let index = 1; index < parts.length; index += 1) {
        const tag = parts[index].trim();
        if (tag === "TYPE_IMAGE") actions.ClassImageLabel = true;
        if (tag === "TYPE_BUTTON") actions.ClassImageButton = true;
        if (tag === "TYPE_FRAME") actions.ClassFrame = true;
        if (tag === "TYPE_SCROLLING_FRAME") actions.ClassScrollingFrame = true;
        if (tag === "TEXT") actions.ClassTextLabel = true;
        if (tag === "IGNORE" || tag === "TEXTURE") actions.Continue = true;
        if (tag === "INDEPENDENT") actions.Independent = true;
        if (tag === "FIT") actions.Fit = true;
        if (tag === "NO_CLIP") actions.NoClip = true;
        if (tag === "GROUP") actions.BreakAfter = true;
    }

    return actions;
}

function resolveImportClassName(nodeName, rawType, isText, settings) {
    const actions = getActionsFromName(nodeName);
    const importFrames = settings.importFramesAsFrames !== false;
    const importText = settings.importTextAsText !== false;

    if (actions.ClassImageButton) return "ImageButton";
    if (actions.ClassImageLabel) return "ImageLabel";
    if (actions.ClassFrame) return "Frame";
    if (actions.ClassScrollingFrame) return "ScrollingFrame";
    if (actions.ClassTextLabel) return "TextLabel";

    const raw = String(rawType || "");

    if (isText === true || raw === "TEXT") {
        return importText ? "TextLabel" : "ImageLabel";
    }

    if (raw === "FRAME" || raw === "GROUP" || raw === "COMPONENT" || raw === "INSTANCE") {
        return importFrames ? "Frame" : "ImageLabel";
    }

    if (isVectorShapeType(raw)) {
        return "ImageLabel";
    }

    return "ImageLabel";
}

function needsRasterImage(className) {
    return className === "ImageLabel" || className === "ImageButton";
}

function collectRasterTargets(nodes, settings, out) {
    for (const node of nodes) {
        if (!node) continue;
        const className = resolveImportClassName(node.name, node.type, node.type === "TEXT", settings);
        if (needsRasterImage(className)) {
            out.push(node);
        }
        if (Array.isArray(node.children) && node.children.length > 0) {
            collectRasterTargets(node.children, settings, out);
        }
    }
}

async function findSceneNodeById(id) {
    return figma.getNodeByIdAsync(id);
}

function formatPluginError(error) {
    if (error instanceof Error && error.message) {
        return error.message;
    }
    if (typeof error === "string" && error.length > 0) {
        return error;
    }
    if (error && typeof error.message === "string" && error.message.length > 0) {
        return error.message;
    }
    try {
        return JSON.stringify(error);
    } catch (_error) {
        return "Unexpected plugin error.";
    }
}

// Figma paint/effect proxies contain Symbols and cannot cross postMessage.
function toPlainJson(value) {
    return JSON.parse(JSON.stringify(value));
}

const RELAY_UPLOAD_URL = "http://localhost:3847/upload-image";
const IMAGE_CACHE_STORAGE_KEY = "openCloudImageCache";
const IMAGE_CACHE_MAX_ENTRIES = 400;

function sanitizeDisplayName(name) {
    const cleaned = String(name || "FigmaImport")
        .replace(/[^a-zA-Z0-9 ]+/g, " ")
        .replace(/\s+/g, " ")
        .trim()
        .slice(0, 50);
    return cleaned.length > 0 ? cleaned : "FigmaImport";
}

function toUint8Array(bytes) {
    if (bytes instanceof Uint8Array) {
        return bytes;
    }
    if (bytes instanceof ArrayBuffer) {
        return new Uint8Array(bytes);
    }
    if (ArrayBuffer.isView(bytes)) {
        return new Uint8Array(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    }
    return new Uint8Array(0);
}

function fnv1aHex(bytes) {
    const data = toUint8Array(bytes);
    let hash = 0x811c9dc5;

    for (let index = 0; index < data.length; index += 1) {
        hash ^= data[index];
        hash = Math.imul(hash, 0x01000193);
    }

    return `${(hash >>> 0).toString(16)}_${data.length}`;
}

async function hashPngBytes(bytes) {
    const data = toUint8Array(bytes);

    if (typeof crypto !== "undefined" && crypto.subtle && typeof crypto.subtle.digest === "function") {
        try {
            const digest = await crypto.subtle.digest("SHA-256", data);
            const hex = Array.from(new Uint8Array(digest))
                .map((value) => value.toString(16).padStart(2, "0"))
                .join("");
            return `${hex}_${data.length}`;
        } catch (_error) {
            // Fall through to FNV.
        }
    }

    return fnv1aHex(data);
}

function imageCacheLookupKey(userId, contentHash) {
    return `${String(userId)}:${contentHash}`;
}

async function loadImageUploadCache() {
    const raw = await figma.clientStorage.getAsync(IMAGE_CACHE_STORAGE_KEY);

    if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
        return {};
    }

    return raw;
}

function readCachedAssetId(cache, key) {
    const entry = cache[key];

    if (typeof entry === "string" && entry.length > 0) {
        return entry;
    }

    if (entry && typeof entry === "object" && typeof entry.assetId === "string" && entry.assetId.length > 0) {
        return entry.assetId;
    }

    return null;
}

function pruneImageUploadCache(cache) {
    const keys = Object.keys(cache);

    if (keys.length <= IMAGE_CACHE_MAX_ENTRIES) {
        return cache;
    }

    const ranked = keys.map((key) => {
        const entry = cache[key];
        const at =
            entry && typeof entry === "object" && typeof entry.at === "number"
                ? entry.at
                : 0;
        return { key, at };
    });

    ranked.sort((left, right) => left.at - right.at);

    const next = Object.assign({}, cache);
    const removeCount = ranked.length - IMAGE_CACHE_MAX_ENTRIES;

    for (let index = 0; index < removeCount; index += 1) {
        delete next[ranked[index].key];
    }

    return next;
}

async function saveImageUploadCache(cache) {
    await figma.clientStorage.setAsync(
        IMAGE_CACHE_STORAGE_KEY,
        pruneImageUploadCache(cache)
    );
}

function isCancelError(error) {
    if (!error) {
        return false;
    }
    if (error.name === "AbortError") {
        return true;
    }
    const message = formatPluginError(error);
    return message === "Upload cancelled." || /aborted|AbortError/i.test(message);
}

// Figma cannot reliably fetch apis.roblox.com (Failed to fetch). Proxy via local relay.
async function uploadPngToOpenCloud(apiKey, userId, displayName, bytes, shouldCancel) {
    if (shouldCancel()) {
        throw new Error("Upload cancelled.");
    }

    const png = toUint8Array(bytes);
    const fetchOptions = {
        method: "POST",
        headers: {
            "Content-Type": "application/octet-stream",
            "x-api-key": apiKey,
            "x-user-id": String(userId),
            "x-display-name": sanitizeDisplayName(displayName),
        },
        body: png,
    };

    if (uploadAbortController && uploadAbortController.signal) {
        fetchOptions.signal = uploadAbortController.signal;
    }

    let response;

    try {
        response = await fetch(RELAY_UPLOAD_URL, fetchOptions);
    } catch (error) {
        if (shouldCancel() || isCancelError(error)) {
            throw new Error("Upload cancelled.");
        }
        throw new Error(
            `Relay upload network error: ${formatPluginError(error)}. Is npm run relay running on port 3847?`
        );
    }

    if (shouldCancel()) {
        throw new Error("Upload cancelled.");
    }

    const text = await response.text();
    let body = null;

    try {
        body = text ? JSON.parse(text) : null;
    } catch (_error) {
        body = null;
    }

    if (!response.ok) {
        const detail = (body && body.error) || text || response.statusText;
        throw new Error(`Open Cloud upload failed (${response.status}): ${detail}`);
    }

    if (!body || !body.assetId) {
        throw new Error("Relay did not return an assetId.");
    }

    return String(body.assetId);
}

function isFrameLikeNode(node) {
    if (!node || typeof node.type !== "string") {
        return false;
    }

    return (
        node.type === "FRAME" ||
        node.type === "COMPONENT" ||
        node.type === "INSTANCE" ||
        node.type === "COMPONENT_SET"
    );
}

function resolveParentFrame(nodes) {
    if (nodes.length === 0) {
        throw new Error("Select at least one node inside a parent frame before syncing.");
    }

    let parentFrame = null;

    for (const node of nodes) {
        const parent = node.parent;

        if (!parent || parent.type === "PAGE" || parent.type === "DOCUMENT") {
            throw new Error(
                `"${node.name}" has no parent frame. Nest the selection under a viewport frame (for example 1920x1080) before syncing.`
            );
        }

        if (!isFrameLikeNode(parent)) {
            throw new Error(
                `"${node.name}" parent is ${parent.type}, not a frame. Nest the selection under a FRAME used as the ScreenGui size.`
            );
        }

        if (!parentFrame) {
            parentFrame = parent;
        } else if (parentFrame.id !== parent.id) {
            throw new Error("All selected nodes must share the same parent frame.");
        }
    }

    return parentFrame;
}

async function exportSelectionWithImages(options) {
    const settings = (options && options.settings) || {};
    const apiKey = options && options.apiKey;
    const userId = options && options.userId;
    const shouldCancel = (options && options.shouldCancel) || (() => false);

    if (!apiKey || !userId) {
        throw new Error("No Open Cloud key saved. Add one with Edit Open Cloud key in the Figma plugin before syncing.");
    }

    const parentFrame = resolveParentFrame(figma.currentPage.selection);
    const payload = await exportSelection();
    const targets = [];
    collectRasterTargets(payload.nodes, settings, targets);

    const imageMap = {};
    const total = targets.length;
    const imageCache = await loadImageUploadCache();
    let imageCacheDirty = false;

    for (let index = 0; index < targets.length; index += 1) {
        if (shouldCancel()) {
            throw new Error("Upload cancelled.");
        }

        const exportedNode = targets[index];
        const sceneNode = await findSceneNodeById(exportedNode.id);

        if (!sceneNode || typeof sceneNode.exportAsync !== "function") {
            continue;
        }

        const label = exportedNode.name || exportedNode.id;

        figma.ui.postMessage({
            type: "uploadProgress",
            current: index,
            total,
            label,
        });

        const exportedImage = await exportSceneNodePng(sceneNode);
        const bytes = exportedImage.bytes;
        const contentHash = await hashPngBytes(bytes);
        const cacheKey = imageCacheLookupKey(userId, contentHash);
        let assetId = readCachedAssetId(imageCache, cacheKey);
        let reused = false;

        if (assetId) {
            reused = true;
            imageCache[cacheKey] = {
                assetId,
                at: Date.now(),
            };
            imageCacheDirty = true;
        } else {
            assetId = await uploadPngToOpenCloud(
                apiKey,
                userId,
                exportedNode.name || `Node_${index}`,
                bytes,
                shouldCancel
            );
            imageCache[cacheKey] = {
                assetId,
                at: Date.now(),
            };
            imageCacheDirty = true;
        }

        exportedNode.imageAssetId = assetId;
        // Prefer bounds measured with the same hide-set as the PNG.
        if (exportedImage.bounds) {
            exportedNode.renderBounds = exportedImage.bounds;
        }
        imageMap[exportedNode.id] = assetId;

        figma.ui.postMessage({
            type: "uploadProgress",
            current: index + 1,
            total,
            label: reused ? `Cached: ${label}` : label,
        });
    }

    if (imageCacheDirty) {
        await saveImageUploadCache(imageCache);
    }

    return {
        meta: payload.meta,
        nodes: payload.nodes,
        rootSize: {
            width: safeNumber(parentFrame.width, 0),
            height: safeNumber(parentFrame.height, 0),
        },
        parentFrame: {
            id: parentFrame.id,
            name: parentFrame.name,
            width: safeNumber(parentFrame.width, 0),
            height: safeNumber(parentFrame.height, 0),
        },
        imageMap,
    };
}

function getSelectionTagState() {
    const selection = figma.currentPage.selection;

    if (selection.length === 0) {
        return {
            selectionCount: 0,
            appliedTags: [],
        };
    }

    let intersection = null;

    for (const node of selection) {
        const { tags } = splitNameAndTags(typeof node.name === "string" ? node.name : "");
        const known = new Set(tags.filter((tag) => TAG_IDS.includes(tag)));

        if (intersection === null) {
            intersection = known;
            continue;
        }

        for (const tag of Array.from(intersection)) {
            if (!known.has(tag)) {
                intersection.delete(tag);
            }
        }
    }

    return {
        selectionCount: selection.length,
        appliedTags: TAG_IDS.filter((tag) => intersection && intersection.has(tag)),
    };
}

function postSelectionTags() {
    figma.ui.postMessage(
        Object.assign(
            {
                type: "selectionTags",
            },
            getSelectionTagState()
        )
    );
}

function retagNodes(nodes, add, remove) {
    for (const tag of [...add, ...remove]) {
        if (!TAG_IDS.includes(tag)) {
            throw new Error(`Unsupported tag: ${tag}. Known tags: ${TAG_IDS.join(", ")}.`);
        }
    }

    const renamed = [];

    for (const node of nodes) {
        if (typeof node.name !== "string") {
            continue;
        }

        const { baseName, tags } = splitNameAndTags(node.name);
        const set = new Set(tags);
        add.forEach((tag) => set.add(tag));
        remove.forEach((tag) => set.delete(tag));

        node.name = composeName(baseName, [...set]);
        renamed.push({ id: node.id, name: node.name });
    }

    return renamed;
}

function tagSelection(tag, action) {
    const selection = figma.currentPage.selection;
    if (selection.length === 0) {
        throw new Error("Select at least one node first.");
    }

    return retagNodes(selection, action === "add" ? [tag] : [], action === "add" ? [] : [tag]).length;
}

async function findSceneNodes(nodeIds) {
    const nodes = [];

    for (const id of nodeIds) {
        const node = await findSceneNodeById(id);

        if (!node || node.type === "PAGE" || node.type === "DOCUMENT") {
            throw new Error(`No layer with id ${id}.`);
        }

        nodes.push(node);
    }

    return nodes;
}

function pageOf(node) {
    let current = node;

    while (current && current.type !== "PAGE") {
        current = current.parent;
    }

    return current;
}

async function selectNodes(nodes) {
    const page = pageOf(nodes[0]);

    if (nodes.some((node) => pageOf(node) !== page)) {
        throw new Error("All layers must be on the same page.");
    }

    if (figma.currentPage !== page) {
        await figma.setCurrentPageAsync(page);
    }

    figma.currentPage.selection = nodes;
    figma.viewport.scrollAndZoomIntoView(nodes);
}

function previewNode(node, settings) {
    const { tags } = splitNameAndTags(node.name);
    const entry = {
        id: node.id,
        name: node.name,
        type: node.type,
        tags,
        size: { width: Math.round(safeNumber(node.width, 0)), height: Math.round(safeNumber(node.height, 0)) },
    };

    if (node.visible === false) {
        entry.hidden = true;
    }

    if (shouldOmitFromExportTree(node.name)) {
        entry.importsAs = null;
        entry.note = hasTag(node.name, "TEXTURE") ? "Baked into the parent's image." : "Skipped.";
        return entry;
    }

    entry.importsAs = resolveImportClassName(node.name, node.type, node.type === "TEXT", settings);

    if (hasTag(node.name, "GROUP")) {
        entry.note = "Children are not exported (@GROUP).";
        return entry;
    }

    if ("children" in node && node.children.length > 0) {
        entry.children = node.children.map((child) => previewNode(child, settings));
    }

    return entry;
}

async function previewImport(nodeId, settings) {
    const roots = nodeId ? await findSceneNodes([nodeId]) : figma.currentPage.selection;

    if (roots.length === 0) {
        throw new Error("Nothing to preview. Pass a nodeId or select layers in Figma.");
    }

    const preview = { nodes: roots.map((node) => previewNode(node, settings)) };

    try {
        const parentFrame = resolveParentFrame(roots);
        preview.parentFrame = {
            id: parentFrame.id,
            name: parentFrame.name,
            width: safeNumber(parentFrame.width, 0),
            height: safeNumber(parentFrame.height, 0),
        };
    } catch (error) {
        preview.importBlocker = `${formatPluginError(error)} To import a screen frame, import its children.`;
    }

    return preview;
}

let uploadCancelled = false;
let uploadAbortController = null;
let syncExportRunning = false;

function abortActiveUpload() {
    uploadCancelled = true;
    if (uploadAbortController) {
        try {
            uploadAbortController.abort();
        } catch (_error) {
            // ignore
        }
    }
}

async function runSyncExport(message) {
    if (syncExportRunning) {
        throw new Error("Sync export already in progress.");
    }

    syncExportRunning = true;
    uploadCancelled = false;
    uploadAbortController =
        typeof AbortController !== "undefined" ? new AbortController() : null;

    try {
        const syncPayload = await exportSelectionWithImages({
            settings: message.settings || {},
            apiKey: message.apiKey,
            userId: message.userId,
            shouldCancel: () => uploadCancelled,
        });

        if (uploadCancelled) {
            throw new Error("Upload cancelled.");
        }

        figma.ui.postMessage({
            type: "syncExportResult",
            payload: toPlainJson(syncPayload),
            agentRequestId: message.agentRequestId,
        });
    } finally {
        syncExportRunning = false;
        uploadAbortController = null;
    }
}

// Commands from AI agents (Sync Host MCP server). Returning undefined means
// the answer comes later: Studio's import decision completes importToStudio.
async function runAgentCommand(message) {
    const args = message.args || {};

    if (message.command === "listTags") {
        return TAG_DEFS;
    }

    if (message.command === "previewImport") {
        return previewImport(args.nodeId, message.settings || {});
    }

    if (message.command === "setTags") {
        const renamed = retagNodes(await findSceneNodes(args.nodeIds || []), args.add || [], args.remove || []);
        postSelectionTags();
        return renamed;
    }

    if (message.command === "importToStudio") {
        await selectNodes(await findSceneNodes(args.nodeIds || []));
        await runSyncExport(message);
        return undefined;
    }

    throw new Error(`Unknown command: ${message.command}`);
}

async function handleUiMessage(message) {
    try {
        if (message.type === "ready") {
            const apiKey = await figma.clientStorage.getAsync("openCloudApiKey");
            const userId = await figma.clientStorage.getAsync("openCloudUserId");

            figma.ui.postMessage({
                type: "credentials",
                apiKey: apiKey || "",
                userId: userId || "",
            });
            figma.ui.postMessage({ type: "tagDefs", tags: TAG_DEFS });
            postSelectionTags();
            return;
        }

        if (message.type === "saveCredentials") {
            await figma.clientStorage.setAsync("openCloudApiKey", String(message.apiKey || ""));
            await figma.clientStorage.setAsync("openCloudUserId", String(message.userId || ""));
            figma.ui.postMessage({
                type: "credentialsSaved",
                message: "Open Cloud credentials saved.",
            });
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

        if (message.type === "syncExport") {
            await runSyncExport(message);
            return;
        }

        if (message.type === "agentCommand") {
            const result = await runAgentCommand(message);

            if (result !== undefined) {
                figma.ui.postMessage({
                    type: "agentResult",
                    agentRequestId: message.agentRequestId,
                    result: toPlainJson(result),
                });
            }
            return;
        }

        if (message.type === "tag") {
            const changed = tagSelection(message.tag, message.action);

            figma.ui.postMessage({
                type: "tagResult",
                message: `Updated ${changed} selected node(s).`,
            });
            postSelectionTags();
        }
    } catch (error) {
        if (isCancelError(error) || uploadCancelled) {
            figma.ui.postMessage({
                type: "uploadCancelled",
                message: "Upload cancelled.",
                agentRequestId: message.agentRequestId,
            });
            return;
        }

        figma.ui.postMessage({
            type: "error",
            message: formatPluginError(error),
            agentRequestId: message.agentRequestId,
        });
    }
}

// Cancel must be handled without awaiting syncExport, or Figma never delivers it.
figma.ui.onmessage = (message) => {
    if (!message || typeof message !== "object") {
        return;
    }

    if (message.type === "cancelUpload") {
        abortActiveUpload();
        figma.ui.postMessage({
            type: "uploadCancelled",
            message: "Upload cancelled.",
        });
        return;
    }

    void handleUiMessage(message);
};

figma.on("selectionchange", () => {
    postSelectionTags();
});
