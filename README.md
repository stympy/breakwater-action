# breakwater-action

GitHub Action for vendors who distribute through [Breakwater](https://breakwaterapp.com): publish a release to Breakwater from CI. It downloads the [`breakwater` CLI](https://github.com/stympy/breakwater-cli), verifies its checksum, and runs `breakwater vendor releases create`.

Runs on Linux and macOS runners (amd64 and arm64). It needs `bash`, `curl` and `jq`, all preinstalled on GitHub-hosted runners.

## Setup

1. In the Breakwater vendor portal, create an API token under **API tokens** with the `write` scope. It starts with `vapi_`.
2. Save it as a repository secret, for example `BREAKWATER_API_TOKEN`.
3. Find your product's id (`prod_...`) as the vendor API shows it. It is the id, not the slug.

## Example workflow

Build your images, push them to your Breakwater registry with a `vtok_` registry token, then publish the release that points at them:

```yaml
name: Release

on:
  push:
    tags: ["v*"]

jobs:
  release:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Build and push images
        id: build
        env:
          REGISTRY_TOKEN: ${{ secrets.BREAKWATER_REGISTRY_TOKEN }} # a vtok_ token
        run: |
          VERSION="${GITHUB_REF_NAME#v}"
          echo "version=$VERSION" >> "$GITHUB_OUTPUT"
          echo "$REGISTRY_TOKEN" | docker login registry.breakwaterapp.com -u token --password-stdin
          docker build -t "registry.breakwaterapp.com/acme/api:$VERSION" .
          docker push "registry.breakwaterapp.com/acme/api:$VERSION"

      - name: Publish the release
        id: breakwater
        uses: stympy/breakwater-action@v1
        with:
          token: ${{ secrets.BREAKWATER_API_TOKEN }} # a vapi_ token with the write scope
          product-id: prod_abc123
          version: ${{ steps.build.outputs.version }}
          notes-file: CHANGELOG.md
          images: |
            api:${{ steps.build.outputs.version }}
          external-images: |
            postgres:16.4
          files: |
            compose.yaml
            ./dist/install.sh=install.sh

      - run: echo "Published ${{ steps.breakwater.outputs.version }} at ${{ steps.breakwater.outputs.url }}"
```

Adjust the registry host, login user and image name to what your Breakwater registry settings show. `images` entries must already be pushed, so run the push step first, and use the same tag in both places (here the tag name without its `v`).

## Inputs

| Input | Required | Description |
| --- | --- | --- |
| `token` | yes | A `vapi_` API token with the `write` scope. Pass it from a secret. |
| `product-id` | yes | The product's id, as the vendor API shows it. |
| `version` | yes | The version to publish. |
| `notes` | no | Release notes (Markdown). Use this or `notes-file`, not both. |
| `notes-file` | no | Path of a file with the release notes. |
| `images` | no | Images from your Breakwater repositories, one per line, as `<repository id or name>:<tag>`. |
| `external-images` | no | Images hosted elsewhere, one reference per line, such as `postgres:16.4`. |
| `files` | no | Files to attach, one per line, as `<path>` or `<path>=<name in the release>`. |
| `cli-version` | no | The `breakwater-cli` release tag to download. Default `v0.3.0`, the first release with the vendor command. |
| `host` | no | Another API origin, for testing. Default: Breakwater. |

## Outputs

| Output | Description |
| --- | --- |
| `version` | The published version. |
| `url` | The release's page in the vendor portal. |

## Notes

- The release is created and published in one step. If the API rejects it (a version that already exists, a token without the `write` scope), the step fails with the API's error message.
- The token goes to the CLI through the `BREAKWATER_API_TOKEN` environment variable, never the command line, and is masked in logs.
- The CLI archive is downloaded from the `breakwater-cli` GitHub release named by `cli-version` and checked against that release's `checksums.txt` before it runs.
- Authentication with GitHub OIDC instead of a token is planned, not available yet.

## Development

`.github/workflows/test.yml` builds the CLI from source, serves it as a local fake release (archive plus `checksums.txt`) so the action's download and checksum path runs for real, and publishes against a small fake API (`test/fake_api.py`). It also checks that a tampered archive and a missing release are rejected, and that API errors fail the step.

Work in progress; see stympy/breakwater-app#187.
