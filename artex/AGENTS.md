# artex: notes for agents

This directory rebuilds [BaaRai/ARTEX](https://github.com/BaaRai/ARTEX)'s image as `ghcr.io/jauderho/artex`. The goal is that it **behaves like upstream's image, minus upstream's failures**, at about 2.7–3 GB where upstream is about 5.3–5.5 GB. Any lost behaviour is a regression, unless `tests/expected.tsv` lists it as a deliberate delta.

## Rules

- The image name has no `-sandbox` suffix.
- Every stage is pinned by digest. The base is `ubuntu:27.04`, and Go stages use `ghcr.io/jauderho/golang`.
- Python is uv's CPython 3.14. 3.15 is blocked because `zstandard` has no cp315 wheels.
- Use bun only, with no npm at build time or in the image. Ubuntu's `nodejs` is there only to run Playwright and retire.js.
- Platforms are linux/amd64 and linux/arm64, which is all uv and bun publish.
- Every version lives in the `env` block of `.github/workflows/artex.yml`. Dockerfile `ARG`s have no defaults.
- Images are prebuilt, so agents must never need registry access at runtime.
- Commit with `git commit -S --signoff`, with no attribution lines. Push only when asked.

## Why it looks the way it does

The Dockerfile comments give the details. Re-run the suite before undoing any of these.

- **Paths.** Agents run as uid 10001 with `HOME` in the data volume, so everything they use lives under `/opt`, never `/root`.
  - Upstream's `/root/.bbot` breaks gowitness, retirejs and legba for that uid; those show as `fixed` in our results.
- **bbot.**
  - Its home is moved to `/opt/bbot-home` by editing the package's `defaults.yml`. Its writable dirs are mode `1777`.
  - The build keeps only the core-deps marker in those dirs and fails if anything else is left.
  - bbot reuses the image's nuclei, legba and retire.js, and Playwright's Chromium. Its own copies are broken on Ubuntu or amd64.
  - The build asserts that bbot's version pins match ours.
  - bbot 3.1.0 is installed with upstream's `meteorjson` pins; `orjson` is removed so the `meteorjson` shim provides it.
  - bbot 3.1.0 no longer installs massdns (upstream neither).
- **Playwright.**
  - MCP and CLI may bundle a prerelease playwright-core. There is no override (one broke playwright-cli 0.1.25); instead the build fails unless every playwright-core in the image wants the same Chromium revision as `PLAYWRIGHT_VERSION`, so there is one Chromium.
  - The headless shell isn't installed (`--no-shell`), because MCP runs full Chromium headless.
  - `@playwright/test` and `puppeteer-core` (version taken from api-recon's lockfile) are prebuilt and found through `NODE_PATH`.
  - `/usr/bin/chromium` links to that one Chromium.
- **Upstream parity (v0.7.3.1).** nuclei-templates are baked in at a pinned tag and commit (public download off), wordlists sit in `/opt/wordlists`, upstream's pip packages are installed at its pins (pyyaml bumped to the first release with CPython 3.14 wheels), and the `artex-exec` user (uid 10001) exists. The apt list mirrors upstream's network and cracking tools.
- **No npm/npx.** A `npx`→`bunx` symlink fails, because bun picks its mode from argv0.
- **Hardening.** There are no setuid binaries. tkinter, Tcl/Tk and IDLE are gone, and so is `fonts-unifont`.
- **Self-checks.** The runtime stage runs every tool, so a broken image fails CI instead of shipping.

## Versions

- Any env key matching `^(BUILD_VERSION|[A-Z0-9_]+_(VERSION|SHA256_AMD64|SHA256_ARM64|COMMIT))$` is passed to the build as a build-arg.
  - A new pin needs one env line plus one `ARG`.
  - Keys that don't match are silently ignored.
- Binaries are checked against SHA-256s pinned in the workflow.
- CI runs when `artex/Dockerfile`, `artex/bbot-deps.py` or the workflow change, and weekly. Docs-only changes don't trigger it.
- To update: `PAT=<user>:<token> scripts/updateDockerDeps.sh [--dryrun]`.
  - `ARTEX_TAG=vX` pins a release.
  - It syncs upstream's pins plus the derived legba, puppeteer, meteorjson, nuclei-templates and pip pins (never older than ours), and validates them all before editing.
  - It commits as Gromit Bot and pushes once at the end.
  - It does not manage `PYTHON_VERSION` or the base-image digests.
  - Keep the script bash 3.2 safe: no `declare -A`, no `${x^^}`.

## Build locally

```bash
args=$(sed -n '/^env:/,/^  REPOSITORY:/p' .github/workflows/artex.yml \
  | grep -E '^  (BUILD_VERSION|[A-Z0-9_]+_(VERSION|SHA256_AMD64|SHA256_ARM64|COMMIT)):' \
  | sed -E 's/^  ([A-Z0-9_]+): "(.*)"/--build-arg \1=\2/')
docker buildx build --platform linux/arm64 --load -t artex:aligned $args artex
# upstream, from a clone of the tag:
docker buildx build --platform linux/arm64 --load -t artex:upstream --build-arg ARTEX_VERSION=<tag> <clone>
```

Use `--platform linux/amd64` and `-amd64` tags for the other arch. amd64 is emulated on Apple silicon and slow, so run builds in the background.

## Differential suite

```bash
artex/tests/run.sh artex:upstream upstream
artex/tests/run.sh artex:aligned aligned
python3 -I artex/tests/compare.py artex/tests/results/{upstream,aligned}.tsv artex/tests/expected.tsv report.md
```

- `compare.py` exits 1 on UNEXPECTED rows. Fix the image, or add an `expected.tsv` row (`delta`, `fixed` or `info`) with a real reason.
- What the suite covers:
  - metadata;
  - checks as uid 10001 against the local target `vulnsite.py`: every tool, playwright-cli, MCP, the npm-flow equivalents and bbot;
  - a bbot run as root;
  - a server boot against `postgres:16-alpine`.
- Known quirks:
  - The bbot URL count races with gowitness, so only page URLs are checked.
  - Upstream's retirejs errors out, so the check counts FINDINGs.
  - Robots needs `web.spider_distance=1`.
- Baseline at v0.7.3.1, with 0 unexpected:
  - arm64: 99 match / 21 delta / 6 fixed.
- Last amd64 run was at v0.7.2: 93 match / 21 delta / 12 fixed.

## Each upstream release

1. Run the updater.
2. Diff upstream's Dockerfile and `skills/` against the previous tag. Look for:
   - new tools;
   - runtime npm/npx use;
   - changes to how MCP is launched;
   - changes to bbot-recon modules, which `BBOT_MODULES` mirrors.
3. Check that MCP, CLI and `PLAYWRIGHT_VERSION` still share one Chromium revision (the build fails otherwise).
4. Check that `PUPPETEER_CORE_VERSION` still matches api-recon's lockfile.
5. Build both images on both arches, run the suite and triage.
6. Clean up the images, volumes and build cache in OrbStack.
