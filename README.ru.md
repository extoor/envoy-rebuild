[English](README.md) | [Українська](README.uk.md) | **Русский**

# envoy-rebuild

<p>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/image.yml?query=branch%3Amain"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/image.yml/badge.svg?branch=main" alt="Image"></a>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/scan.yml"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/scan.yml/badge.svg" alt="Image scan (trivy)"></a>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/upstream.yml"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/upstream.yml/badge.svg" alt="Upstream release"></a>
  <a href="https://github.com/extoor/envoy-rebuild/actions/workflows/checks.yml?query=branch%3Amain"><img src="https://github.com/extoor/envoy-rebuild/actions/workflows/checks.yml/badge.svg?branch=main" alt="Checks"></a>
  <a href="https://github.com/extoor/envoy-rebuild/pkgs/container/envoy-rebuild"><img src="https://img.shields.io/badge/ghcr.io-extoor%2Fenvoy--rebuild-2496ed?logo=docker&logoColor=white" alt="ghcr.io/extoor/envoy-rebuild"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue" alt="License: Apache-2.0"></a>
</p>

[Envoy](https://github.com/envoyproxy/envoy): бинарный файл из официального образа релиза, без изменений, на текущей
базе distroless. Upstream пересобирает свой образ только с новым релизом Envoy, поэтому между релизами в его базе могут
быть известные уязвимости HIGH / CRITICAL (1.40.2: glibc CVE-2026-136270). Это не форк, здесь ничего не компилируется.

Образ: `ghcr.io/extoor/envoy-rebuild:<envoy-version>-sec` (linux/amd64, linux/arm64); пересборка той же версии Envoy
(новая база) — `-sec-r2` и так далее. Также `latest` и `sha-…`.

## Чем отличается от образа upstream

| | upstream `envoyproxy/envoy:distroless-v…` | этот образ |
|---|---|---|
| бинарный файл Envoy | официальная сборка | тот же файл |
| база | distroless (glibc) дня релиза | `gcr.io/distroless/base-nossl-debian13:nonroot`, текущая, закреплена по digest |
| пользователь, entrypoint, команда, конфиг по умолчанию | 65532, `envoy -c /etc/envoy/envoy.yaml` | те же |
| HIGH / CRITICAL (trivy) | 1.40.2: 1 | 0, проверяется на каждой сборке и ежедневно |

## Пример: прокси containerd только для чтения

[test/containerd-readonly.yaml](test/containerd-readonly.yaml) даёт клиенту читать контейнеры Docker из containerd и
больше ничего: Envoy слушает Unix-сокет, который может открыть только пользователь клиента, и пропускает
`Version/Version` и `Containers/Get` в namespace `moby`; любой другой вызов получает `PERMISSION_DENIED`. Именно это
нужно cAdvisor (отдельно или в Grafana Alloy), чтобы назвать контейнеры Docker, когда Docker использует containerd
image store, без доступа к сокету containerd, равного root. Тестовый workflow запускает именно это против containerd
раннера.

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

Клиент дальше использует `/run/<client>-containerd/containerd.sock` (cAdvisor: `containerd_host`). Журнал доступа в
stdout показывает каждый вызов с его gRPC-статусом; отклонённый подскажет, какой метод разрешить, если он
действительно нужен.

Настройки: [документация Envoy](https://www.envoyproxy.io/docs); здесь ничего не меняется.

## Обновления

- **Базовый образ и actions**: Dependabot; не-major обновление workflow сливает, как только тест зелёный, и публикует
  `latest` / `sha-…`. Чтобы выпустить релизный тег с новой базой, поднимите `REVISION` в release.env (тег `-sec-r<n>`)
  и добавьте запись в CHANGELOG.
- **Новый релиз Envoy**: ежедневная проверка [upstream](.github/workflows/upstream.yml) становится красной. Тогда
  прочитайте release notes, задайте первый `FROM` в Dockerfile `envoyproxy/envoy:distroless-v<version>@<digest>`,
  `ENVOY_VERSION=<version>` и `REVISION=1` в release.env, добавьте `## <version>-sec` в CHANGELOG.md, push. Workflow
  образа тестирует и публикует `<version>-sec`.

## Проверки

Каждая сборка: trivy (HIGH / CRITICAL — ошибка), пользователь 65532, версия Envoy, в образе нет shell, пример конфига
проходит валидацию, и тест прокси containerd только для чтения (разрешённые вызовы проходят; список, образы, tasks,
snapshots, namespaces и изменения отклоняются; сокет `0600` пользователя). Ежедневно: trivy для `latest` (вкладка
Security). Каждый push: gitleaks по всей истории, actionlint, release.env соответствует Dockerfile, CHANGELOG
соответствует release.env.

Образы собираются только в GitHub Actions. Provenance:
`gh attestation verify oci://ghcr.io/extoor/envoy-rebuild:<tag> -R extoor/envoy-rebuild`.

## Лицензия

Apache-2.0 ([LICENSE](LICENSE)), как и сам Envoy (© авторы Envoy Project).
