---
name: build-gltfpack
description: Release a new version of Fieldwire's gltfpack from this meshoptimizer fork. Creates and pushes a new tag from the latest master, or uses an existing tag, then builds and zips gltfpack in the fieldwire_3d_converter dev container and creates the GitHub release. Use when the user wants to release, tag, build, package or zip gltfpack / meshoptimizer, cut a new fw version, or rebuild a zip for an existing tag.
---

# Release gltfpack

Two repos are involved:

- **This repo** (the meshoptimizer fork), where the tag is made. Run every command from its root.
- **fieldwire_3d_converter**, written `<converter>` below, whose dev container does the build. It is expected next to this repo (`../fieldwire_3d_converter`). Always use its absolute path.

## Make sure the converter repo is cloned

Do this first, for new and existing tags alike:

```bash
git -C ../fieldwire_3d_converter remote get-url origin
```

- **It prints the `Fieldwire/fieldwire_3d_converter` URL:** the repo is there. Use it as it is; do not pull, switch branches or touch local changes.
- **The folder does not exist:** clone it, telling the user where it is going:

  ```bash
  git clone git@github.com:Fieldwire/fieldwire_3d_converter.git ../fieldwire_3d_converter
  ```

  The clone needs the user's SSH key and writes outside this repo, so the Bash sandbox can block it. Run it in the Terminal panel instead if so. If GitHub refuses access, stop and show the error.

  A fresh clone has no `.env`, which the build needs. Do not create it: point the user to the setup section of `<converter>/README.md`, and wait until they say it is in place before step 5.
- **The folder exists but is something else:** stop and ask the user. Do not overwrite or delete it.

## Start here: new or existing tag

List the existing release tags, newest first:

```bash
git ls-remote --tags --refs --sort=-v:refname https://github.com/Fieldwire/meshoptimizer.git 'v.*-fw-*'
```

Show the user the full list of tag names, then ask with AskUserQuestion which tag to build:

- **New tag from current master** as the first option.
- The three newest existing tags, one option each. Say in the question that an older tag can be typed in under "Other".

Ask every time, unless the user already named a tag or said they want a new one. Only accept an existing tag that is in the list.

- **New tag:** continue with step 1.
- **Existing tag:** skip steps 1 to 4 and go to step 5. This repo's branch does not matter, because the build clones the tag from GitHub.

In both cases, if `bim_local` is already running and the user only wants the zip, steps 5 to 7 can be skipped too.

## 1. Update master

```bash
git status --short --branch
git switch master
git pull --ff-only --tags origin master
```

If there are uncommitted changes to tracked files, stop and ask the user what to do with them. Do not stash or discard them. If the pull is not a fast-forward, or `master` has commits that are not on `origin/master`, stop and show the user: the tag should only contain what has been merged.

## 2. Agree on the tag name

```bash
bash .claude/skills/build-gltfpack/scripts/propose_tag.sh
```

Names follow `v.<upstream_version>+<upstream_short_sha>-fw-<fieldwire_patch_version>`. The script detects the upstream part and increments the Fieldwire part. If it cannot detect upstream, it reuses the last tag's upstream part.

If it reports 0 commits since the last tag, tell the user there is nothing new to release, and ask whether to build an existing tag instead.

Otherwise show the last tag, the proposed one and the commits it adds, and ask the user to confirm the name or give another.

## 3. Create the tag

Ask the user what this release fixes or does now. Their answer is the tag message, so do not write it for them; you may offer a draft based on the commits.

Create an annotated tag, passing the message on stdin so that quotes in it are safe:

```bash
git tag -a '<tag>' -F - <<'MSG'
<message>
MSG
```

Show the result with `git show --no-patch '<tag>'`.

## 4. Push the tag

```bash
git push origin '<tag>'
```

The build clones from GitHub, so the tag has to be there first. A pushed tag is public to the team and awkward to change, so push only after the user has seen the final name and message.

If the user's settings deny `git push`, do not run it in any other way. Put the command in its own `bash` code block, so the app gives it a Run button, and ask the user to click it.

Before continuing, check that this prints the tag:

```bash
git ls-remote --tags --refs origin 'refs/tags/<tag>'
```

## Running the build steps

Step 6 stays attached to the container and step 7 is interactive, so each occupies a terminal. Run steps 5 to 8 in the user's Terminal panel with `mcp__terminal__run_in_terminal` (load it with ToolSearch if it is deferred), not in Bash, so the user can watch and type into them. Pass this repo's absolute path as `cwd` when opening a tab, and keep the `tab_id` of every tab you open: step 9 closes them.

If the terminal tools are unavailable, give the user the commands to run themselves, noting that steps 7 and 8 each need another terminal.

## 5. Build the image

Open a tab titled `bim container` and run:

```bash
AWS_DEFAULT_PROFILE=build make -C <converter> dev_setup
```

`build` is the AWS profile with access to the ECR registry in `<converter>/scripts/build/image_builder.sh`. If the user has no profile with that name, ask which one to use and substitute it here and in the login command below.

Keep the `AWS_DEFAULT_PROFILE` prefix. The script calls `aws` without `--profile`, so it otherwise uses the default from the user's shell, which may not exist.

The build can take several minutes. Follow it with `read_terminal` and `wait_for_output_ms`. Continue only once it has succeeded and the prompt is back.

If it fails, stop and show the error:

- Expired or missing SSO token: put `aws sso login --profile build` in its own `bash` code block, so the app gives it a Run button, and ask the user to click it and finish the browser sign-in. Do not run it yourself in any tool while the user's settings deny `aws` commands. When they say it is done, rerun this step and carry on through the remaining steps without asking again.
- Cannot connect to the Docker daemon: ask the user to start Docker Desktop, then retry.
- `.env` not found: tell the user the converter repo needs one. Do not read or create it.

## 6. Start the container

In the same tab (pass its `tab_id`):

```bash
make -C <converter> containers_start
```

This does not return, which is expected. Wait until the output shows that `bim_local` has started or is attached. If it exits instead, stop and show the error.

## 7. Open a shell in the container

Leave the first tab running. Open a second tab titled `bim shell` and run:

```bash
make -C <converter> bim_bash
```

Read the tab to confirm there is a container prompt, normally in `/app`. Leave this tab free for the user while the build runs.

## 8. Build and zip gltfpack

Open a third tab titled `gltfpack build` and run this with the tag:

```bash
docker exec -i bim_local bash -s -- '<tag>' < .claude/skills/build-gltfpack/scripts/build_gltfpack.sh
```

The script runs inside the container. It clones this fork from GitHub into `/app/meshoptimizer` (or reuses the clone there), checks out the tag, builds gltfpack with cmake, installs `zip` and creates the archive. That clone is separate from this repo. `/app` is `<converter>` on the user's machine, so the zip appears in `<converter>/meshoptimizer/` and needs no separate copy step.

It is done when it prints `GLTFPACK_ZIP_READY`. If it reports uncommitted changes in the clone, stop and ask the user what to do with them; do not discard them.

The zip is named `gltfpack-<tag>-<arch>.zip`, with the container's real architecture. On an Apple Silicon Mac that is `aarch64`. Do not rename it to `x86_64`: the binary would not run there.

## 9. Stop the container and close the terminals

Only after `GLTFPACK_ZIP_READY`, and once the zip is confirmed to exist in `<converter>/meshoptimizer/` on the user's machine. If the build failed, leave everything open so the user can investigate.

Use `mcp__terminal__stop_terminal_tab` (load it with ToolSearch if it is deferred), in this order:

1. Close the `gltfpack build` and `bim shell` tabs with `close: true`.
2. Send Ctrl-C to the `bim container` tab by calling it without `close`. This stops `bim_local`. Wait until the tab is back at its prompt; read it to confirm the container stopped.
3. Close the `bim container` tab with `close: true`.

Close only tabs this run opened. If a tab cannot be closed because the user has typed in it, leave it and tell them. If `bim_local` was already running before this run, leave it running and say so.

If the terminal tools are unavailable, tell the user to press Ctrl-C in the container's terminal and close the others.

## 10. Create the GitHub release

Use the GitHub CLI. It needs the user's `gh` login, which the Bash sandbox hides, so a config or authentication error there does not mean they are logged out.

Check whether the tag already has a release:

```bash
gh release view '<tag>' --repo Fieldwire/meshoptimizer
```

If it has one, show it and ask whether to add the zip to it with `gh release upload '<tag>' '<zip>' --repo Fieldwire/meshoptimizer`. Do not use `--clobber` unless the user agrees to replace the existing file.

Otherwise, have GitHub draft the notes. This creates nothing:

```bash
gh api repos/Fieldwire/meshoptimizer/releases/generate-notes -f tag_name='<tag>' -f previous_tag_name='<previous_tag>' --jq .body
```

Show the user the release name (the tag), the notes and the zip to be attached. Only the `aarch64` zip is needed: older releases also have an `x86_64` one, but it is no longer used, so do not mention it as missing.

Then ask with AskUserQuestion whether they want you to release it to GitHub:

- **Yes, publish it** as the first option.
- **No, I'll do it myself**: skip the rest of this step and give the browser instructions in Finish.

Ask every time, because the repo is public. If they answer with changes to the notes, apply them, show the result and ask again.

Only on a yes, create it:

```bash
gh release create '<tag>' '<zip>' --repo Fieldwire/meshoptimizer --verify-tag --title '<tag>' --notes-file - <<'NOTES'
<approved notes>
NOTES
```

Confirm with `gh release view` that the zip is attached, and give the user the release link.

## Finish

Tell the user where the zip is (full path), which tag and architecture it holds, whether the container was stopped and the tabs closed, and the release link if there is one.

If the release was not created, because `gh` is missing or not logged in, or the user prefers the browser, output these instructions instead, with the tag and zip path filled in:

> **To finish the release:**
>
> 1. Open [the tag on GitHub](https://github.com/Fieldwire/meshoptimizer/releases/tag/<url_encoded_tag>) and create a release from it.
> 2. Use the name of the tag as the release name: `<tag>`
> 3. Add brief release notes.
> 4. Attach the zip file: `<absolute path to the zip>`

In the link, write the `+` in the tag as `%2B`.
