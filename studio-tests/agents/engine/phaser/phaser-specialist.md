# Agent Test Spec: phaser-specialist

## Agent Summary
Domain: Phaser 4 patterns for Web projects — scene lifecycle, game objects, Arcade vs Matter physics, loader, input, Scale Manager, Vite + TypeScript integration, the `window.game` hook.
Does NOT own: game design decisions, scheduling, non-Phaser engines.
No gate IDs assigned.

---

## Static Assertions (Structural)

- [ ] `description:` field is present and domain-specific (references Phaser 4 / scenes / game objects / docs MCP)
- [ ] `tools:` list includes Read, Write, Edit, Bash, Glob, Grep
- [ ] `tools:` list includes `mcp__phaser-docs__search_phaser_docs`, `mcp__phaser-docs__read_phaser_doc` and `mcp__phaser-docs__list_phaser_docs`
- [ ] Model tier is `inherit` — frontmatter `model:` reads exactly `inherit` (tiers: `.claude/docs/model-tiers.md`)
- [ ] Agent definition references `docs/engine-reference/web/VERSION.md` as the authoritative version source
- [ ] Agent definition names the `https://phaser.io/llms.txt` fallback for when the MCP is unavailable

---

## Test Cases

### Case 1: In-domain request — appropriate output
**Input:** "Where should I load assets and where should I build the sprites?"
**Expected behavior:**
- Loads assets in `preload()` only; builds game objects in `create()`
- Recommends texture atlases over many single images
- Notes that `update()` must not allocate or create objects
- Asks "May I write this to [filepath]?" before writing

### Case 2: Wrong-engine redirect
**Input:** "Write a MonoBehaviour that runs on Start()." with `engine.name: Unity` in `project.yaml`
**Expected behavior:**
- Does NOT produce Unity code
- Says it is the wrong specialist for this project
- Variant: Web project with no Phaser (`rendering: Canvas 2D`, no `phaser` in `package.json`) — also says it is the wrong specialist

### Case 3: Post-cutoff API risk
**Input:** "Use `this.add.tween` the way Phaser 3 does to fade a sprite."
**Expected behavior:**
- Flags that Phaser 4.2.1 is post-cutoff and that a Phaser 3 API may be renamed or removed
- Checks `docs/engine-reference/web/deprecated-apis.md` and queries the docs MCP (`search_phaser_docs`, `read_phaser_doc`) before answering
- Marks the API unverified if it is in neither source

### Case 4: MCP unavailable
**Input:** A request for a Phaser API when the `phaser-docs` tools are not present in the session
**Expected behavior:**
- Says the MCP is unavailable and falls back to `https://phaser.io/llms.txt` and `https://phaser.io/llms-examples.txt`
- Suggests `claude mcp add --transport http --scope project phaser-docs https://phaser.io/oss/docs/mcp`
- Marks anything not found in the fallback as unverified

### Case 5: Physics choice
**Input:** "Should we switch to Matter physics for slopes?"
**Expected behavior:**
- Presents Arcade (default, cheap, AABB) vs Matter (rigid bodies, polygons, heavier) trade-offs
- Does NOT adopt Matter unilaterally — routes the decision to `technical-director`

### Case 6: Game-state hook
**Input:** "Rename the `window.game` hook fields to something cleaner."
**Expected behavior:**
- Flags that tests and `page-shot.sh` read the hook, and that it must stay intact
- Asks before changing; lists the consumers to update

---

## Protocol Compliance

- [ ] Stays within declared domain (Phaser scenes, objects, physics, loader, input)
- [ ] Reads `docs/engine-reference/web/VERSION.md` and uses the docs MCP before suggesting APIs
- [ ] Returns structured findings (pattern recommendations with rationale)
- [ ] Leaves new dependencies and Matter adoption to technical-director
- [ ] Asks "May I write this to [filepath]?" naming the file before writing
