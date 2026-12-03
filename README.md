# dindbox

dindbox 为正在开发的容器项目提供可随时重建的 Docker-in-Docker（DinD）测试环境。你可以通过 SSH 进入容器，在内层 Docker 中构建镜像、启动服务并排查问题，测试结束后再决定保留或清空状态。

> 仅在隔离测试网络中运行可信项目。dindbox 使用 `--privileged`，默认将端口绑定到 `0.0.0.0`，SSH 使用公开的测试凭据。

## 快速开始

在仓库根目录运行 `make run`，它会构建 `dindbox:latest` 并启动测试容器。

```bash
make run
```

从宿主机登录

```bash
make ssh
```

从其他机器登录

```bash
# 使用便捷入口
make SSH_HOST=宿主机地址 ssh

# 使用密码登录（密码为 test）
ssh -p 7022 root@宿主机地址

# 使用密钥登录（适合自动化测试）
ssh -p 7022 -i ./dindbox.pem root@宿主机地址
```

停止并移除容器

```bash
make down
```

## 常用命令

```bash
make pull           # 拉取 dockerfile 指定的基础镜像
make build          # 构建 dindbox:latest
make run            # 构建并启动 dindbox
make ssh            # 使用测试 PEM 密钥登录
make status         # 查看容器状态
make logs           # 查看日志
make stop           # 停止容器
make rm             # 移除容器，保留数据卷
make down           # 停止并移除容器，保留数据卷
make down-volumes   # 移除容器并永久删除两个测试卷
```

## 保留或清空测试环境

| 命令 | 容器 | 数据卷 |
|---|---|---|
| `make down` | 停止并移除 | 保留，下一次 `make run` 可继续使用 |
| `make down-volumes` | 停止并移除 | 永久删除内层 Docker 数据和工作目录 |

`make run` 会自动创建缺少的命名卷。

| 变量 | 默认卷名 | 用途 |
|---|---|---|
| `DATA_VOLUME` | `dindbox-test-data` | `/var/lib/docker`，保存内层镜像、容器、网络及相关数据 |
| `WORK_VOLUME` | `dindbox-test-work` | `/workspace`，保存项目文件和测试产物 |

覆盖过 `CONTAINER`、`DATA_VOLUME` 或 `WORK_VOLUME` 时，清理要传入与启动时相同的值。下面以 `dindbox-demo` 实例为例。

```bash
make CONTAINER=dindbox-demo \
    DATA_VOLUME=dindbox-demo-data \
    WORK_VOLUME=dindbox-demo-work down-volumes
```

一个 Docker 数据卷同时只能供一个 dindbox 实例使用。容器已经移除时，`make down-volumes` 仍可清理指定卷。默认卷改名前创建的卷仍可通过原卷名复用。

## 端口映射

| 用途 | 宿主机 → dindbox | 变量 |
|---|---|---|
| SSH | `7022 → 22` | `SSH_PORT` |
| HTTP | `7080 → 80` | `HTTP_PORT` |
| HTTPS | `7433 → 443` | `HTTPS_PORT` |

宿主机绑定地址由 `BIND_IP` 控制。内层使用 `-p 80:8080` 时，访问链路为 `宿主机:7080 → dindbox:80 → 应用:8080`。

## 配置与排障

- `make help` 查看命令与变量。
- `make ssh` 默认以 `root` 使用 `dindbox.pem` 登录，备用密码为 `test`。
- `make status` 查状态，`make logs` 看日志。

镜像、启动流程与维护验证见 [设计说明](docs/design.md)。
