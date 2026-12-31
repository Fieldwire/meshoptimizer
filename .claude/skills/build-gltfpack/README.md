# build-gltfpack

A Claude Code skill that releases Fieldwire's fork of gltfpack: it tags this repo, builds and zips the binary in the 3D converter container, and publishes the GitHub release.

It automates the manual process documented in Confluence: **[Release gltfpack](https://fieldwire.atlassian.net/wiki/spaces/ENGINEERIN/pages/2320957448/Release+gltfpack)**.

This README is a reference for people. Claude follows [SKILL.md](SKILL.md), so change that file to change what the skill does.

## Usage

In Claude Code, from the root of this repo:

```
/build-gltfpack
```

Claude asks which tag to build, and asks again before publishing anything to GitHub.

### Prerequisites

- Your changes are merged into `master`
- Docker Desktop is running
- An AWS profile named `build` with access to the converter's ECR registry
- `fieldwire_3d_converter` cloned next to this repo, with its `.env` in place (the skill clones the repo if it is missing, but you add the `.env`)
- The GitHub CLI (`gh`), logged in, if you want Claude to publish the release

## What it does

| Manual step (Confluence) | With the skill |
|---|---|
| 1. Merge into `master` | **You do this first.** The skill then updates your local `master`. |
| 2. Decide on a new tag | Proposes the next tag for you to confirm, or builds an existing one. |
| 3. Create and push the tag | Creates the tag with your message. If your settings block `git push`, you run the push yourself. |
| 4. Run the 3D converter container | Builds the image, then starts the `bim_local` container. |
| 5. Clone the repo and check out the tag | Done inside the container. |
| 6. Build gltfpack | Done inside the container with `cmake`. |
| 7. Zip the executable | Creates `gltfpack-<tag>-<arch>.zip`. |
| 8. Create the GitHub release | Drafts the notes and publishes the release with the zip if you approve. Otherwise it prints the browser steps. |

It also stops the container and closes the terminal tabs it opened.

The zip ends up in `fieldwire_3d_converter/meshoptimizer/`.

### Differences from the Confluence page

- **ARM only.** The page builds both x86 and ARM. We now use only ARM, so the skill makes one `aarch64` zip.

## Tag format

```
v.<upstream_version>+<upstream_short_sha>-fw-<fieldwire_patch_version>
```

For example, `v.0.21+26d4419-fw-1.4` is Fieldwire patch `1.4` on top of upstream commit `26d4419` (version `0.21`).

- **Same upstream commit:** bump only the Fieldwire suffix, for example `1.0` to `1.1`.
- **Different upstream commit:** bump `<upstream_version>` and update `<upstream_short_sha>`.

## Doing it by hand

If you can't use the skill, these are the commands behind it. Replace the example tag with yours.

1. From an up-to-date `master`, create and push the tag:

   ```bash
   git tag -a v.0.21+26d4419-fw-1.0 -m "Fieldwire patched v1 on top of 26d4419"
   git push origin v.0.21+26d4419-fw-1.0
   ```

2. Build and start the converter container. See the Confluence guides on [pulling the Docker images](https://fieldwire.atlassian.net/wiki/x/AwDgxg) and [running the converter locally on a Mac](https://fieldwire.atlassian.net/wiki/x/D4Bw6g).

3. Inside the container, clone the repo and check out the tag:

   ```bash
   yum install -y git   # if needed
   git clone https://github.com/Fieldwire/meshoptimizer.git
   cd meshoptimizer
   git checkout v.0.21+26d4419-fw-1.0
   ```

4. Build it, following the end of the [gltfpack README](https://github.com/Fieldwire/meshoptimizer/tree/master/gltf):

   ```bash
   cmake . -DMESHOPT_BUILD_GLTFPACK=ON -DCMAKE_BUILD_TYPE=Release
   cmake --build . --target gltfpack --config Release
   ```

5. Zip the executable:

   ```bash
   yum install -y zip
   zip gltfpack-v.0.21+26d4419-fw-1.0-aarch64.zip gltfpack
   ```

6. From the tag on GitHub, create a release. Name it after the tag, add brief release notes and attach the zip.

## Files

| File | Purpose |
|---|---|
| [SKILL.md](SKILL.md) | The instructions Claude follows |
| [scripts/propose_tag.sh](scripts/propose_tag.sh) | Works out the next tag name |
| [scripts/build_gltfpack.sh](scripts/build_gltfpack.sh) | Runs inside the container to clone, build and zip gltfpack |
