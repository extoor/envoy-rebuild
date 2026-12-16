**English** | [Українська](README.uk.md) | [Русский](README.ru.md)

# envoy-rebuild

<p>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/image.yml?query=branch%3Amain"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/image.yml/badge.svg?branch=main" alt="Image"></a>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/scan.yml"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/scan.yml/badge.svg" alt="Image scan (trivy)"></a>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/upstream.yml"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/upstream.yml/badge.svg" alt="Upstream release"></a>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/checks.yml?query=branch%3Amain"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/checks.yml/badge.svg?branch=main" alt="Checks"></a>
  <a href="https://github.com/extoor/envoy-rebuild/pkgs/container/envoy-rebuild"><img src="https://img.shields.io/badge/ghcr.io-extoor%2Fenvoy--rebuild-2496ed?logo=docker&logoColor=white" alt="ghcr.io/extoor/envoy-rebuild"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue" alt="License: Apache-2.0"></a>
</p>

[Envoy](https://github.com/envoyproxy/envoy): the binary of the official release image, unchanged, on the current
distroless base. Upstream rebuilds its image only with a new Envoy release, so between releases its base can carry
known HIGH / CRITICAL vulnerabilities (1.40.2: glibc CVE-2026-136270). Not a fork, nothing is compiled here.

Image: `ghcr.io/extoor/envoy-rebuild:<envoy-version>-sec` (linux/amd64, linux/arm64); a rebuild of the same Envoy
version (new base) is `-sec-r2`, and so on. Also `latest` and `sha-…`.

## What differs from the upstream image

| | upstream `envoyproxy/envoy:distroless-v…` | this image |
|---|---|---|
| Envoy binary | official build | the same file |
| base | distroless (glibc) of the release day | `gcr.io/distroless/base-nossl-debian13:nonroot`, current, pinned by digest |
| user, entrypoint, command, default config | 65532, `envoy -c /etc/envoy/envoy.yaml` | the same |
| HIGH / CRITICAL (trivy) | 1.40.2: 1 | 0, checked on every build and daily |

## Example: read-only proxy for containerd

[test/containerd-readonly.yaml](test/containerd-readonly.yaml) lets a client read the containers of Docker from
containerd and nothing else: Envoy listens on a Unix socket that only the client's user can open and passes
`Version/Version` and `Containers/Get` in the namespace `moby`; every other call gets `PERMISSION_DENIED`. This is what
cAdvisor (alone or in Grafana Alloy) needs to name Docker containers when Docker uses the containerd image store,
without access to the containerd socket, which equals root. The test workflow runs exactly this against the runner's
containerd.

```yaml
services:
  containerd-proxy:
    image: ghcr.io/extoor/envoy-rebuild:1.40.2-sec   # pin the digest as well: 1.40.2-sec@sha256:…
    command: [-c, /etc/envoy/envoy.yaml, --disable-hot-restart, --concurrency, "1", --log-level, warn]
    user: "<uid of the client>:<gid of the client>"
    group_add: ["<gid of /run/containerd/containerd.sock>"]
    network_mode: none
    read_only: true
    cap_drop: [ALL]
    security_opt: [no-new-privileges:true]
    mem_limit: 64m
    pids_limit: 64
    volumes:
      - /run/containerd/containerd.sock:/run/containerd/containerd.sock:ro
      - ./containerd-readonly.yaml:/etc/envoy/envoy.yaml:ro
      - /run/<client>-containerd:/socket   # directory 0700, owned by the client's user
```

The client then uses `/run/<client>-containerd/containerd.sock` (cAdvisor: `containerd_host`). The access log on stdout
shows each call with its gRPC status; a refused one says which method to allow, if it is really needed.

Settings: the [Envoy documentation](https://www.envoyproxy.io/docs); nothing changes here.

## Updates

- **Base image and actions**: Dependabot; a non-major update is merged by the workflow once the test is green, and
  `latest` / `sha-…` are published. To publish a release tag with the new base, raise `REVISION` in release.env
  (tag `-sec-r<n>`) and add a CHANGELOG entry.
- **A new Envoy release**: the daily [upstream](.github/workflows/upstream.yml) check turns red. Then read the release
  notes, set the first `FROM` of the Dockerfile to `envoyproxy/envoy:distroless-v<version>@<digest>`,
  `ENVOY_VERSION=<version>` and `REVISION=1` in release.env, add `## <version>-sec` to CHANGELOG.md, push. The image
  workflow tests and publishes `<version>-sec`.

## Checks

Every build: trivy (HIGH / CRITICAL fails), user 65532, the Envoy version, no shell in the image, the example config
validates, and the read-only containerd proxy test (allowed calls pass, listing, images, tasks, snapshots, namespaces
and updates are refused; socket `0600` of the user). Daily: trivy of `latest` (Security tab). Every push: gitleaks over
the whole history, actionlint, release.env matches the Dockerfile, CHANGELOG matches release.env.

Images are built only by GitHub Actions. Provenance:
`gh attestation verify oci://ghcr.io/extoor/envoy-rebuild:<tag> -R extoor/envoy-rebuild`.

## License

Apache-2.0 ([LICENSE](LICENSE)), as Envoy itself (© the Envoy Project authors).
