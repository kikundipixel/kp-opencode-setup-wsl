---
name: excalidraw
description: Use when a diagram, sketch, wireframe, flowchart, state machine or box-and-arrow picture would settle a design question faster than prose; when sketching rival screen layouts or awkward cases before writing UI variants or a demo; when the user asks for a drawing, sketch, whiteboard, flow or diagram; or when an existing .excalidraw file needs reading or writing in OpenChamber.
---

# Excalidraw

Excalidraw is installed as an OpenChamber extension: it renders `.excalidraw` and Obsidian `.excalidraw.md` files as an editable hand-drawn canvas in the Files view. There is **no MCP server, no CLI and no drawing API** — your entire surface is the file.

**You write the JSON. The human draws on the canvas. OpenChamber owns saving.**

## When to use

- The question is "what shape is this?" — a flow, states, data model, architecture, layout.
- A prototype needs its rival layouts or awkward cases made concrete before any code.
- The human asks for a sketch, diagram, whiteboard or drawing, or an existing `.excalidraw`
  file needs reading back after they edited it.

Not for anything that must run — a drawing holds no state, so it can never *be* a prototype.

## The loop

1. **Write** a minimal valid scene, next to the code it is about. Copy the element field sets in [SCENE-FORMAT.md](SCENE-FORMAT.md) exactly; one missing field drops the whole file back to plain text.
2. **Hand it over** with the `openchamber` tool's `file.open` action on that path. Do not tell them to go find it in the Files view. If `openchamber` is unavailable, give the absolute path.
3. **Read it back** when they change it — they drag boxes by hand, so the file on disk is the shared state.

## Three rules

1. **Sketch before you build.** A drawing costs minutes; rival layouts and awkward cases are worth settling before you write a variant or a demo.
2. **The drawing is evidence, never the answer.** It rides to the throwaway branch with the prototype, not into main.
3. **Never hand a drawing over as the prototype.** Prototypes run: a clickable demo, or real variants on a real route. A drawing that survives into main is a mockup nobody can drive.

## You cannot see it

You read coordinates and the words inside shapes; you never see the picture.

- **Space boxes by arithmetic**, on a grid with generous gaps, tracking each rect so labels
  cannot collide. Conventions are in [SCENE-FORMAT.md](SCENE-FORMAT.md).
- **When placement or routing matters, render a throwaway preview** — approximate the rects and
  arrows into an SVG or PNG under `/tmp/opencode`, look at it, delete it. This catches overlap
  and mis-routed arrows that reading JSON cannot.

The human describes visual problems in words, and moves things themselves.

## Common mistakes

| Mistake | Fix |
| --- | --- |
| Inventing a tool, MCP server or API | There is none. Write the file. |
| Inventing element fields, or omitting required ones | Copy the field sets in SCENE-FORMAT.md. |
| Telling the human to open the Files view | Call `openchamber` `file.open` on the path. |
| Treating arrow `points` as cumulative | They are offsets from the arrow's own `x`/`y`. |
| Writing a generator or a README for a small sketch | Hand-write the JSON. One file, nothing beside it. |
| Drawing instead of building | The prototype still gets built, and still runs. |

To show a human how to ask for drawings, point them at [PROMPTING.md](PROMPTING.md).
