# Scene format reference

Everything here is verified against the installed extension's own parser
(`~/.config/openchamber/extensions/excalidraw/src/scene.ts` and `document.ts`) and its
shipped samples. Read that source if a file misbehaves — it is short.

## Which file to write

| File | Use |
| --- | --- |
| `*.excalidraw` | **Default.** Plain JSON. Write this. |
| `*.excalidraw.md` | Obsidian drawing. Only touch one that already exists. |

Choose `.excalidraw` unless the target file already is an Obsidian `.md`.

Matching is case-insensitive: the format is decided by a lowercased `.endsWith('.excalidraw.md')`,
so `Board.Excalidraw.MD` counts as an Obsidian drawing.

## Detection — what makes a file render

The extension mounts the canvas when **either**:

- the trimmed content starts with `{` **and** parses as JSON **and** `elements` is an array, **or**
- the content matches the `## Drawing` block rule below.

An **empty file is also mountable** — it opens as a blank canvas.

Anything else — non-empty, unparseable, or an `elements` that is not an array — reports
"unsupported" and the user just sees text. This is the failure mode behind a missing field
making a file render as JSON.

## The envelope

```json
{
  "type": "excalidraw",
  "version": 2,
  "source": "https://github.com/openchamber/openchamber-excalidraw",
  "elements": [],
  "appState": { "gridSize": 20, "viewBackgroundColor": "#ffffff" },
  "files": {}
}
```

`appState` is optional in practice, but `viewBackgroundColor` (`#ffffff`) keeps the canvas
readable in a dark theme. `files` holds pasted images — see below.

## Element field sets

Copy these **exactly**. Extra fields are ignored; missing ones break rendering.

**Rectangle / ellipse / diamond** (change `type`; `roundness` `{"type": 3}` for
rectangle, `{"type": 2}` for diamond, `null` for ellipse):

```json
{
  "id": "box-1",
  "type": "rectangle",
  "x": 80, "y": 80, "width": 200, "height": 80,
  "angle": 0,
  "strokeColor": "#1e1e1e",
  "backgroundColor": "#a5d8ff",
  "fillStyle": "solid",
  "strokeWidth": 2,
  "strokeStyle": "solid",
  "roughness": 1,
  "opacity": 100,
  "groupIds": [],
  "frameId": null,
  "roundness": { "type": 3 },
  "seed": 1,
  "version": 1,
  "versionNonce": 2,
  "isDeleted": false,
  "boundElements": null,
  "updated": 1,
  "link": null,
  "locked": false
}
```

**Text** — the rectangle set, with `roundness: null`, plus:

```json
{
  "id": "text-2",
  "type": "text",
  "x": 100, "y": 108, "width": 160, "height": 25,
  "angle": 0,
  "strokeColor": "#1e1e1e", "backgroundColor": "transparent",
  "fillStyle": "solid", "strokeWidth": 2, "strokeStyle": "solid",
  "roughness": 1, "opacity": 100,
  "groupIds": [], "frameId": null, "roundness": null,
  "seed": 2, "version": 1, "versionNonce": 3,
  "isDeleted": false, "boundElements": null, "updated": 1,
  "link": null, "locked": false,
  "text": "Open a file",
  "originalText": "Open a file",
  "fontSize": 20,
  "fontFamily": 5,
  "textAlign": "center",
  "verticalAlign": "middle",
  "containerId": null,
  "autoResize": true,
  "lineHeight": 1.25
}
```

**Arrow** — the rectangle set with `roundness: {"type": 2}`, plus:

```json
{
  "type": "arrow",
  "x": 280, "y": 120, "width": 120, "height": 0,
  "points": [[0, 0], [120, 0]],
  "startArrowhead": null,
  "endArrowhead": "arrow"
}
```

`line` is the same with both arrowheads `null`.

### Rules that actually bite

- **`points` are offsets from the arrow's own `x`/`y`, not cumulative.** A second point of
  `[120, 0]` lands 120px right of `x`; writing `[240, 0]` overshoots. For an elbow, emit the
  corner as its own point: `[[0,0],[0,60],[120,60]]` with `width`/`height` set to the
  bounding span (`120` / `60`).
- **`width`/`height` must match the geometry** you described. They are not recomputed for
  you; a wrong `width` on an arrow distorts its hit box.
- **`seed` and `versionNonce`**: any unique integers. Reusing one across elements is fine
  in practice, reusing within an element is not meaningful.
- **Text is not bound to shapes.** Keep `containerId: null` and place the label as its own
  element centred in the box (`x = box.x + 20`, `y = box.y + box.height/2 - 12`). Binding
  text to a container makes the parser repair bindings, which is more to get wrong than it
  is worth by hand.
- **`fontFamily: 5` is Excalifont**, the hand-drawn default. `1` is legacy Virgil, `2`
  Helvetica, `3` a code font.
- **`roughness: 1`** gives the sketchy look. `0` is straight, `2` is very rough.
- **`strokeColor` / `backgroundColor`** are hex strings. `backgroundColor: "transparent"`
  for outlines and labels. Handy fills: `#a5d8ff` blue, `#b2f2bb` green, `#ffec99` yellow,
  `#ffc9c9` red, `#d0bfff` violet.

### Layout convention

A grid beats placement-by-eye every time, since you cannot see the result:

- Boxes `200x80`, origin at `x = 80 + column * 280`, `y = 80 + row * 180`.
- Leave `60`+ clearance between a label's right edge and the next box.
- Text width ≈ `fontSize * 0.6 * characters`; a 20px label of 20 characters needs ~240px,
  which is wider than a `200` box — shorten the label or widen the box.
- Rows for a flow read left to right; put failure branches on a second row below the step
  they hang off, never overlapping row 1.

## Pasted screenshots

Images live in the envelope's `files` map (an Excalidraw `BinaryFiles` object of data URLs),
and the extension serialises them, so a screenshot pasted on the canvas survives save and
reload. You cannot paste one — but the human can, which is the single best answer to
"what should this look like": screenshot the real page, draw on it, and you read the
annotation back as elements.

## Obsidian `.excalidraw.md`

Only edit this shape if the file already is one. Everything outside the payload is
preserved verbatim on save, and a compressed drawing stays compressed.

````markdown
---
excalidraw-plugin: parsed
tags: [excalidraw]
---

# Notes outside the drawing

Any prose here survives untouched.

# Excalidraw Data

## Text Elements

## Drawing
```json
{ "type": "excalidraw", "version": 2, "elements": [], "appState": {}, "files": {} }
```
%%
````

Constraints from the parser's regex:

- The heading must match `^(#{1,6}[ \t]+Drawing[^\n]*\r?\n)` at line start — one to six
  `#`, at least one space or tab, then the word `Drawing`. `## Drawing` is conventional.
- **No backticks anywhere between the `## Drawing` line and the opening fence.**
- The fence is ```` ```json ```` or ```` ```compressed-json ````. Use `json` — plain JSON is
  readable and diffable, and the extension preserves whichever it found.
- `compressed-json` payloads are lz-string base64, chunked at 256 characters and joined
  with a blank line. Do not hand-write these; use the `json` fence instead.
- Keep `## Text Elements` present but empty. The OpenChamber extension does not read it.

## Validation checklist

Before handing a scene over:

1. `python3 -c "import json,sys; d=json.load(open(sys.argv[1])); assert isinstance(d['elements'], list)" <file>`
   — or `jq '.elements | type'`.
2. Every element carries its full field set above (compare against `samples/flow.excalidraw`
   in the extension directory, which is the canonical example).
3. No two rects overlap; no label extends past its box's right or bottom edge.
4. Every arrow's `points` bounding span equals its `width`/`height`.

When placement matters, render an approximate SVG/PNG of the rects and arrows into
`/tmp/opencode` and look at it. It is throwaway; it is the only way you get to see the
drawing.
