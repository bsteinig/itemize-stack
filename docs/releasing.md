# Releasing Itemize

This document owns Itemize's version scheme, image tags, release notes, and the
release checklist. Production upgrade and rollback procedures are in
[deployment.md](deployment.md).

## Version scheme

Itemize has one product version, [Semantic Versioning](https://semver.org/),
owned by annotated `vX.Y.Z` tags on `itemize-stack`. A stack tag pins exact
`itemize-graphql` and `itemize-web` commits, so the tag fully identifies the
API, the web app, and the image built from them.

- The submodules are not tagged or versioned on their own. Their
  `package.json` versions are `0.0.0` and are not the product version.
  `itemize-iOS` is outside the V1.0 release and is not part of the image.
- The closed beta ships as prereleases of 1.0: `1.0.0-beta.1`, `1.0.0-beta.2`,
  and so on. `1.0.0` is tagged when the
  [V1.0 backlog](../README.md#v10-scope-and-backlog) is complete.
- Each beta increments `beta.N`, whether it contains features or only fixes.
  After `1.0.0`, increment MAJOR for breaking changes to self-hosting or data
  compatibility, MINOR for features, and PATCH for fixes.
- Releases are cut from `main` in order. There are no release branches.
- Builds that are not tagged report the previous release plus commit metadata,
  for example `1.0.0-beta.1+3.gabc1234` (3 commits after the tag). Builds with
  no release in their history report `0.0.0+gabc1234`. Local images and
  development servers report `development`.

### Where the version appears

| Surface | Source |
| --- | --- |
| `GET /health` (`version`, `commit`) | `ITEMIZE_VERSION`, `ITEMIZE_COMMIT` image environment |
| Web **Account > About Itemize** | `VITE_ITEMIZE_VERSION`, set at build time |
| Image tags and OCI labels | `docker/metadata-action` in CI |

[`scripts/ci/image-version.sh`](../scripts/ci/image-version.sh) computes the
version and commit in CI, and the `Dockerfile` receives them as build arguments.
The image build context excludes `.git`, so the version cannot be derived inside
the build.

## Image tags

Images are published to `ghcr.io/bsteinig/itemize-stack` by
[`ci-cd.yml`](../.github/workflows/ci-cd.yml).

| Event | Tags |
| --- | --- |
| Release tag `v1.0.0-beta.2` | `1.0.0-beta.2`, `latest`, `sha-…` |
| Release tag `v1.2.0` | `1.2.0`, `1.2`, `latest`, `sha-…` |
| Push to `main` | `edge`, `main`, `sha-…` |
| Pull request | Built, not published |

`latest` always points to the most recently tagged release. During the beta,
that includes prereleases. Revisit this after `1.0.0` if prereleases should stop
moving `latest`. The manual arm64 workflow publishes the same tags with an
`-arm64` suffix. Run it against the tag (`gh workflow run build-arm64.yml --ref
v1.0.0-beta.2`) for a release.

## Release notes

The single source of release notes is
[`itemize-web/src/content/release-notes.json`](../itemize-web/src/content/release-notes.json).
It lives in the web submodule so the web app can import it at build time. CI
reads the same file from the tagged submodule commit to write the GitHub
Release.

```json
{
  "releases": [
    {
      "version": "1.0.0-beta.2",
      "date": "2026-11-10",
      "title": "Short name for the release",
      "summary": "One or two sentences for users.",
      "changes": [
        { "type": "new", "text": "Plain-text description of a change." },
        { "type": "fixed", "text": "…" }
      ],
      "upgradeNotes": ["Optional steps for self-hosters."]
    }
  ]
}
```

- `releases` is ordered newest first, and every version must be unique.
  `version` is SemVer without `v` or build metadata. `date` is `YYYY-MM-DD`.
- `type` is one of `new`, `improved`, `fixed`, or `security`. All text is
  plain text, not Markdown or HTML.
- `upgradeNotes` is optional and is for operators. Use it for required
  configuration changes, migrations that need attention, or tag changes.
- [`itemize-web/src/lib/release-notes.ts`](../itemize-web/src/lib/release-notes.ts)
  defines the Zod schema and exports the typed `releaseNotes` data used by the
  web app. Its test enforces the ordering and uniqueness rules.
  [`scripts/release-notes.mjs`](../scripts/release-notes.mjs) checks the entry
  being released and renders the GitHub Release body.
- Write notes for beta users, not developers. Describe what changed for them;
  leave out refactors, tests, and internal tooling. Never include secrets, user
  data, or the names of private beta users.

The GitHub repositories are private, so GitHub Releases are for operators. The
web app is the user-facing place for release notes.

## Release checklist

1. **Gather changes.** From an up-to-date stack checkout with submodules, run
   `scripts/changes-since-release.sh`. It lists commits in the stack and in
   each image submodule since the last tag.
2. **Write notes.** In `itemize-web`, add the new entry at the top of
   `release-notes.json`, with `date` set to the planned release day. Run
   `pnpm check` and `pnpm test`, then merge the change to `itemize-web` `main`.
3. **Pin the submodules.** In the stack, update `itemize-graphql` and
   `itemize-web` to the commits being released (both on their `main`), then
   merge to stack `main`. Run [quality checks](../AGENTS.md#local-quality-gates)
   on that state.
4. **Tag.** On a clean `main` that matches `origin/main`, run
   `scripts/release.sh 1.0.0-beta.2 --dry-run`, review the summary, then run it
   again without `--dry-run`. The script checks the branch, the working tree,
   whether the tag already exists, the notes entry, version ordering, and that
   the pinned submodule commits are on their `main`. It then pushes an
   annotated tag.
5. **Publish.** The tag build fails before building if the notes entry is
   missing. Otherwise it publishes the image tags above, then creates the GitHub
   Release from the notes. Betas are marked as prereleases. Re-running the job
   updates the release instead of failing. For arm64 hosts, also run the arm64
   workflow on the tag.
6. **Deploy and verify.** Upgrade following
   [Update an installation](deployment.md#update-an-installation). Then confirm
   that `GET /health` reports the new `version` and that **Account > About
   Itemize** shows it.

To fix a release that was published with a mistake, tag the next beta. Do not
move or reuse a published tag.
