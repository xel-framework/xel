# Making a release

For those who publish XEL.

1. On `dev-server`, write the version in `CHANGELOG.md`, in each `resource.toml` and `fxmanifest.lua`, and in the SDK.
   Then `node tools/sdk.mjs` and `node tools/versions.mjs`: servers read `versions.json` on `main`, and tell their owner
   that this version is out as soon as it is there. Merge to `main` only when the release is ready to be published.
2. `node tools/releases.mjs`, with every tag fetched (`git fetch --tags`), and commit `tools/releases.json`. It holds
   short fingerprints of what each file was in the releases so far. The installer compares with them: a file that is what
   some release had there was never changed by the owner, and can be replaced. Without the last release in it, a server
   set up by hand or from the pack can't be updated properly: that happened with 1.1.0.
3. `node tests/install.test.mjs`: a first install, then real updates from each 1.x release.
4. The server suites, on the platform's release this version is for. Run them by hand on `dev-server`:
   `node tools/ci-suites.mjs --run --full`.
5. Build the pack and try it once on an empty server, then once more over a server that already has characters:
   `preparer.cmd` must leave `data/db` and `server.toml` as they are.
6. Merge to `main`, tag `v*`, publish the release with the pack.
