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

## 多实例隔离

同一宿主机上可以运行多个互不干扰的实例：`PREFIX` 为容器名、hostname 和命名卷添加前缀，`PORT_BASE` 计算一组互不冲突的宿主机端口。

```bash
make run PREFIX=lab1 PORT_BASE=8000
make run PREFIX=lab2 PORT_BASE=9000
```

创建的资源：

| 对象 | 默认（未设置 `PREFIX`） | `PREFIX=lab1` |
| --- | --- | --- |
| 容器 / hostname | `dindbox` | `lab1-dindbox` |
| 内层 Docker 卷 | `dindbox-test-data` | `lab1-dindbox-test-data` |
| 工作卷 | `dindbox-test-work` | `lab1-dindbox-test-work` |
| SSH | `7022` | `8022` |
| HTTP | `7080` | `8080` |
| HTTPS | `7433` | `8433` |

`PREFIX` 只允许小写字母、数字和连字符，且不能以连字符开头或结尾，最大 55 个字符；不设置时不加前缀。`PORT_BASE` 默认为 `7000`，合法范围 `1..65102`，三个端口分别按 `PORT_BASE+22`、`PORT_BASE+80`、`PORT_BASE+433` 计算，也可继续用 `SSH_PORT`、`HTTP_PORT`、`HTTPS_PORT` 单独覆盖。

操作已有实例时传入相同的 `PREFIX`；连接 SSH 还需要相同的 `PORT_BASE`：

```bash
make ssh PREFIX=lab1 PORT_BASE=8000
make status PREFIX=lab1
make logs PREFIX=lab1
make down PREFIX=lab1
make down-volumes PREFIX=lab1
```

镜像仍共用 `dindbox:latest`，`pull` 和 `build` 不需要 `PREFIX`；各实例的内层 Docker 数据和工作目录由各自命名卷隔离。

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

设置过 `PREFIX` 时，卷名为 `<PREFIX>-dindbox-test-data` 和 `<PREFIX>-dindbox-test-work`，清理时传入相同前缀：

```bash
make PREFIX=lab1 down-volumes
```

如果手动覆盖过 `CONTAINER`、`DATA_VOLUME` 或 `WORK_VOLUME`，清理时同样要传入与启动时相同的值。

一个 Docker 数据卷同时只能供一个 dindbox 实例使用。容器已经移除时，`make down-volumes` 仍可清理指定卷。默认卷改名前创建的卷仍可通过原卷名复用。

## 端口映射

默认 `PORT_BASE=7000`，端口映射如下；可通过 `PORT_BASE` 整体调整，或用对应变量单独覆盖。

| 用途 | 宿主机端口 | 默认宿主机 → dindbox | 变量 |
|---|---|---|---|
| SSH | `PORT_BASE + 22` | `7022 → 22` | `SSH_PORT` |
| HTTP | `PORT_BASE + 80` | `7080 → 80` | `HTTP_PORT` |
| HTTPS | `PORT_BASE + 433` | `7433 → 443` | `HTTPS_PORT` |

宿主机绑定地址由 `BIND_IP` 控制。默认情况下内层使用 `-p 80:8080` 时，访问链路为 `宿主机:7080 → dindbox:80 → 应用:8080`。

## 配置与排障

- `make help` 查看命令、变量及多实例示例。
- `make ssh` 默认以 `root` 使用 `dindbox.pem` 登录，备用密码为 `test`。
- `make status` 按容器名精确匹配查状态，`make logs` 查看指定实例日志。

镜像、启动流程与维护验证见 [设计说明](docs/design.md)。
