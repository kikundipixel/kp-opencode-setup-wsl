# How to ask for drawings (plain-English guide)

You have a whiteboard installed inside OpenChamber. This explains how to ask for a
drawing, what you get back, and how to change it.

## What you actually have

OpenChamber now opens `.excalidraw` files as a drawing canvas instead of showing you a wall
of JSON. Anything drawn there saves like a normal file: `Ctrl+S`, autosave, the usual
unsaved-changes prompt, and the source toggle when you want to peek at the raw text.

It is a **whiteboard, not a code tool**. It cannot run anything. It draws.

## Seeing your drawing

You usually do not have to do anything — when the model creates a drawing it should open it
in front of you in the Files panel. If it does not, the file's path was given to you: open
the Files view, navigate there, and click the `.excalidraw` file. Fullscreen gives the canvas
the whole window.

The very first drawing you open needs internet for a moment, because Excalidraw fetches its
hand-drawn font from a CDN. After that it is cached.

## Asking for one

Be concrete about the thing you want to see, not about Excalidraw. The model knows about the
tool; what it cannot guess is your subject. Copy any of these and swap the bracketed part:

**A flow, with the branches that usually get forgotten**

> Sketch the flow for [entering an expense and having it approved] as an Excalidraw drawing.
> Include the failure branches and any loop-back, not just the happy path.

**A state machine, when "which moves are even legal" is the question**

> Sketch the states for [an order, from draft to refunded] and the legal moves between them.
> Put the illegal-but-tempting move somewhere visible so I can see why it is blocked.

**Three rival layouts for one screen**

> Give me three visibly different layouts for [the settings page] as an Excalidraw drawing —
> different structure, not different colours. I'll pick one and you build it properly after.

**A data shape**

> Sketch the entities and their links for [a booking system] as an Excalidraw drawing. I want
> to see whether a single booking can span two rooms, or whether the model forces me to split it.

**Architecture, when you cannot remember what talks to what**

> Sketch what talks to what for [the notifications pipeline] as an Excalidraw drawing, and mark
> where the prototype would live.

**The best one: draw on the real thing**

> Here is a screenshot of [the current page]. Put it on an Excalidraw canvas so I can circle
> what is wrong and you can read my notes back.

Screenshots work because pasted images are stored inside the drawing file, so they survive
saving and reopening.

## Changing it afterwards

Two ways, both fine:

- **Say it in words** — "the retry arrow should come back into step 2, not step 1". Fastest for
  anything about meaning.
- **Move it yourself.** Open the canvas, drag the boxes, save. The file on disk is the shared
  state and the model re-reads it, so your edits are not lost. Best for anything about layout.

Worth knowing: the model **cannot see the picture**. It reads coordinates and the words inside
the shapes. So it will not notice that two boxes overlap unless you say so — or unless it
rendered itself a throwaway preview, which is what it should do when placement matters.

## When to sketch, and when to just build

Sketching is cheap and changing your mind on paper costs nothing. Build straight away when the
question is already sharp.

The tie-in with the prototyping flow: when a task is a prototype, sketching belongs **before**
the building, and the drawing is **not** the prototype.

- The prototype itself is still a real artifact — in Matt's flow, either a clickable demo you
  can press buttons on, or real variants wired into a route you can visit.
- The drawing is the working-out and the record. It gets committed alongside the prototype on
  the throwaway branch, so a year from now you can see why the thing looks the way it does.
- A drawing promoted into `main` on its own is a mockup nobody can drive.

So: **sketch before you build, and never let the drawing stand in for the build.**

## What not to bother asking for

- **Anything that must run.** No buttons, no state, no page that renders. If you want to press
  things, ask for the prototype.
- **Pixel-perfect design.** Boxes are placed by arithmetic. It is a whiteboard, not Figma.
- **Export to PNG.** OpenChamber owns the file and the canvas cannot write elsewhere, so there
  is no export inside the app. Take a screenshot if you need an image.
- **Mermaid or text-to-diagram.** That converter is deliberately left out of this build.
- **A drawing on your phone.** Web and desktop only; on mobile the file shows as text.

## Where drawings should live

Next to the code they are about, so the context is obvious — and clearly throwaway if they are
prototype working-out. Ask for the path if the model does not tell you; it is one line.

## If a drawing opens as text

The file is being shown as plain JSON, which means the extension did not mount it. Check, in
order:

1. The extension is installed: Settings → Extensions should list it, from
   `https://github.com/openchamber/openchamber-excalidraw`.
2. The file is named `.excalidraw` or `.excalidraw.md`.
3. The file is valid: it starts with `{` and has an `elements` array. A single missing field on
   one element can break the whole file — ask the model to validate it.

## Your files

The extension lives at `~/.config/openchamber/extensions/excalidraw`, with its own samples in
`samples/`. The agent-facing rules are in the `excalidraw` skill next to this file.
