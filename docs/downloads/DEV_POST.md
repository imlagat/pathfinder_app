---
title: I built a local file-path finder that answers in 5 ms
tags: python, macos, webdev, showmywork
published: false
---

# I built a local file-path finder that answers in 5 ms

I got tired of hunting through Finder for a file I knew existed but could not name. Spotlight is great when you remember a word in the filename, but it is a separate habit from "where did that thing get installed?" — and I wanted one place that answered both, with paths I could copy or reveal.

## What I tried

The first version was a small Python HTTP server that ran `mdfind -name <query>` and fell back to `os.walk` over common folders. It worked, but every keystroke-triggered search paid process startup plus metadata lookup, and the folder walk could take seconds on a machine with a few large app bundles.

## What worked

I split the problem into two speeds:

1. A background index of common folders, stored in SQLite and mirrored in memory as `(lowercase_name, info)` pairs. A query is one substring scan plus a stable sort, so it stays in single-digit milliseconds.
2. Spotlight as a fallback only when the index returns fewer than five hits. That covers files outside the indexed roots without making every search wait on `mdfind`.

The core of the fast path is deliberately boring:

```python
def index_search(query, limit=200):
    needle = query.casefold()
    with index_lock:
        matches = [info for lower, info in index_rows if needle in lower]
    return rank(matches, needle, limit)
```

Ranking prefers exact filename matches, then prefix matches, then sorts by path so results are stable:

```python
def rank(items, needle, limit=200):
    items.sort(
        key=lambda item: (
            item["name"].casefold() != needle,
            not item["name"].casefold().startswith(needle),
            item["path"].casefold(),
        )
    )
    return items[:limit]
```

Two details mattered more than expected:

- **Do not descend into `.app`, `.framework`, or `.bundle` directories during indexing.** Index the bundle itself as an "Application" result, but skipping its internals cut the index from ~286,000 entries (40 s to build) to ~52,000 entries (8 s to build) with no loss for the questions I actually ask.
- **Keep the server bound to `127.0.0.1` and serve only an explicit allowlist of static files.** No directory browsing, no `shell=True`, and `open -R` / `explorer /select` are called through argument lists on validated, existing paths.

On this machine the result is ~5 ms for an indexed query and ~270 ms when Spotlight has to fill in. The UI shows the elapsed time and which source answered, so the slow path is visible rather than mysterious.

## Packaging

The "installer" is intentionally small: a macOS `.app` bundle built with `hdiutil` into a `.dmg`, and a Windows `.exe` produced by PyInstaller in a GitHub Actions `windows-latest` job. Both just start the local server and open the default browser — no embedded browser to keep updated. The index lives in `~/.pathfinder`, not inside the app bundle, so it survives reinstalls.

## What I would do differently

- Make the index build incremental from filesystem events instead of rebuilding every 15 minutes.
- Add an optional semantic mode; keyword matching still fails when you remember an idea rather than a name.
- Ship a real Windows build locally instead of relying on CI artifacts — cross-compiling a PyInstaller binary from macOS is not a thing.

## Community context

- [I built look because Spotlight didn’t match how I work.](https://dev.to/kunkka19xx/i-built-look-because-spotlight-didnt-match-how-i-work-3bmh) by [@kunkka19xx](https://dev.to/kunkka19xx) made the copy-path/reveal-in-Finder actions feel mandatory rather than optional.
- [EmbeddingGemma 2 vs Mac Spotlight: 30/30 vs 5/30, offline on my Mac](https://dev.to/akartit/embeddinggemma-2-vs-mac-spotlight-3030-vs-530-offline-on-my-mac-3pao) by [@akartit](https://dev.to/akartit) is a good measurement of where keyword search stops, which is why I kept the fallback instead of pretending Spotlight is enough.

---

_AI disclosure: this draft was written with agent assistance. Review the AI involvement setting on DEV before publishing._
