# Flow executor docs (reference)

Source: https://executor.flowauth.net/docs
Saved snapshot: `flow-executor.html` (full docs page, includes the embedded function catalogue).

## Relevant for this hub

- `getgenv()` — executor environment table. Our hub stores flags there:
  - `__SniperDuelHubActive`
  - `__SniperDuelHubCore`
  - `__WindUISource`
- `loadstring(source, chunkName?)` — compiles Luau source into a function. Used by `main.lua`.
- `hookmetamethod(object, metamethod, hook)` — used for `__namecall` silent aim and optional `mouse.Hit` `__index` hook.
- `getnamecallmethod()` — method name inside a `__namecall` hook.
- `checkcaller()` — distinguishes executor threads from game threads inside hooks.
- `restorefunction(hook)` / `oth.unhook(target)` — for cleanup if hooks need to be reversed.
- `getrawmetatable`, `makewritable`, `makereadonly` — metamethod helpers.
- `getrenv()` — game environment, separate from executor `_G`/`shared`.
- `identifyexecutor()` — returns `"Flow", "2.0"`.

## Notes

Flow's `_G` and `shared` are separate from the game's. `rawget(_G, key)` is safe for guard flags.
`hookmetamethod` raises if the metamethod is missing, so all hook installs in this hub are wrapped in `pcall`.
