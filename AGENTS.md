# Beneath the Village

- Keep changes as simple as possible. Use Godot's built-in nodes, containers, and signals before writing custom layout or input code.
- Reuse existing components and gameplay rules. Extract shared code when it eliminates real duplication and keeps the callers easy to follow.
- Keep UI changes at the UI layer. Preserve existing gameplay and save behavior unless the task calls for a change.
- Test changes through their normal entry points. Add regression coverage for behavior the existing checks do not cover.
