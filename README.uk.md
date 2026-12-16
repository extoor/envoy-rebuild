[English](README.md) | **Українська** | [Русский](README.ru.md)

# envoy-rebuild

<p>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/image.yml?query=branch%3Amain"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/image.yml/badge.svg?branch=main" alt="Image"></a>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/scan.yml"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/scan.yml/badge.svg" alt="Image scan (trivy)"></a>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/upstream.yml"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/upstream.yml/badge.svg" alt="Upstream release"></a>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/checks.yml?query=branch%3Amain"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/checks.yml/badge.svg?branch=main" alt="Checks"></a>
  <a href="https://github.com/extoor/envoy-rebuild/pkgs/container/envoy-rebuild"><img src="https://img.shields.io/badge/ghcr.io-extoor%2Fenvoy--rebuild-2496ed?logo=docker&logoColor=white" alt="ghcr.io/extoor/envoy-rebuild"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue" alt="License: Apache-2.0"></a>
</p>

[Envoy](https://github.com/envoyproxy/envoy): бінарний файл з офіційного образу релізу, без змін, на актуальній базі
distroless. Upstream перезбирає свій образ лише з новим релізом Envoy, тож між релізами його база може мати відомі
вразливості HIGH / CRITICAL (1.40.2: glibc CVE-2026-136270). Це не форк, тут нічого не компілюється.

Образ: `ghcr.io/extoor/envoy-rebuild:<envoy-version>-sec` (linux/amd64, linux/arm64); перезбірка тієї ж версії Envoy
(нова база) — `-sec-r2` і так далі. Також `latest` і `sha-…`.

## Чим відрізняється від образу upstream

| | upstream `envoyproxy/envoy:distroless-v…` | цей образ |
|---|---|---|
| бінарний файл Envoy | офіційна збірка | той самий файл |
| база | distroless (glibc) дня релізу | `gcr.io/distroless/base-nossl-debian13:nonroot`, актуальна, закріплена за digest |
| користувач, entrypoint, команда, конфіг за замовчуванням | 65532, `envoy -c /etc/envoy/envoy.yaml` | ті самі |
| HIGH / CRITICAL (trivy) | 1.40.2: 1 | 0, перевіряється на кожній збірці та щодня |

## Приклад: проксі containerd тільки для читання

[test/containerd-readonly.yaml](test/containerd-readonly.yaml) дозволяє клієнту читати контейнери Docker з containerd
і нічого більше: Envoy слухає Unix-сокет, який може відкрити лише користувач клієнта, і пропускає `Version/Version` та
`Containers/Get` у namespace `moby`; будь-який інший виклик отримує `PERMISSION_DENIED`. Саме це потрібно cAdvisor
(окремо або в Grafana Alloy), щоб назвати контейнери Docker, коли Docker використовує containerd image store, без
доступу до сокета containerd, який рівноцінний root. Тестовий workflow запускає саме це проти containerd раннера.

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

Клієнт далі використовує `/run/<client>-containerd/containerd.sock` (cAdvisor: `containerd_host`). Журнал доступу в
stdout показує кожен виклик з його gRPC-статусом; відхилений підкаже, який метод дозволити, якщо він справді потрібен.

Налаштування: [документація Envoy](https://www.envoyproxy.io/docs); тут нічого не змінюється.

## Оновлення

- **Базовий образ і actions**: Dependabot; не-major оновлення workflow зливає, щойно тест зелений, і публікує
  `latest` / `sha-…`. Щоб випустити релізний тег з новою базою, підніміть `REVISION` у release.env (тег `-sec-r<n>`) і
  додайте запис у CHANGELOG.
- **Новий реліз Envoy**: щоденна перевірка [upstream](.github/workflows/upstream.yml) стає червоною. Тоді прочитайте
  release notes, задайте перший `FROM` у Dockerfile `envoyproxy/envoy:distroless-v<version>@<digest>`,
  `ENVOY_VERSION=<version>` і `REVISION=1` у release.env, додайте `## <version>-sec` у CHANGELOG.md, push. Workflow
  образу тестує й публікує `<version>-sec`.

## Перевірки

Кожна збірка: trivy (HIGH / CRITICAL — помилка), користувач 65532, версія Envoy, у образі немає shell, приклад конфігу
проходить валідацію, і тест проксі containerd тільки для читання (дозволені виклики проходять; список, образи, tasks,
snapshots, namespaces і зміни відхиляються; сокет `0600` користувача). Щодня: trivy для `latest` (вкладка Security).
Кожен push: gitleaks по всій історії, actionlint, release.env відповідає Dockerfile, CHANGELOG відповідає release.env.

Образи збираються лише в GitHub Actions. Provenance:
`gh attestation verify oci://ghcr.io/extoor/envoy-rebuild:<tag> -R extoor/envoy-rebuild`.

## Ліцензія

Apache-2.0 ([LICENSE](LICENSE)), як і сам Envoy (© автори Envoy Project).
