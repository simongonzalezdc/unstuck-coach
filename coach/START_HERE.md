# Start Here

Use this when you want Unstuck Coach to help immediately. The coach behavior
lives in the project files; this file is only the human setup path.

## Fast Path

1. Open the live demo: `https://unstuck.kyanitelabs.tech/chat/`.
2. Or run the one-line installer from `README.md` ("How To Use"); it asks one question and loads the coach into Claude Code, Hermes, or a Codex / AI IDE folder for you.
3. Start with the stuck point in front of you. Messy input is expected.

## If You Are Using Codex Or An AI IDE

Codex and AI IDEs read `AGENTS.md` from the folder: open the folder as the workspace (the installer's `codex` / `folder` host clones it and prints the Codex line). An IDE that ignores `AGENTS.md` can be pointed at the same files:

- `coach/PROJECT_INSTRUCTIONS.md`
- `coach/identity.md`
- `coach/rules.md`
- `coach/examples.md`
- `reference/coaching-protocols.md`
- `reference/signal-map.md`
- `reference/safety-boundaries.md`

Then start with whatever is actually stuck. Do not write a perfect prompt first.

## Coach Quality Check

The coach should:

- Accept messy input.
- Name the friction without blame.
- Give one next move the user can do without decoding a system.
- Ask for one tiny check or state signal.
- Avoid articles, giant menus, moralizing, and vague continuations.

## Natural First Messages

```text
I need a coach to get started on this.
```

```text
I need to pay the bill, eat something, and answer the text, but I am frozen.
```

```text
My inbox and calendar are a mess and I do not know what is real.
```

```text
idea: make a shutdown checklist for Sunday nights
```

```text
That message makes me feel like I did something wrong.
```
