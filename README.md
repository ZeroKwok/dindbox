# dindbox 运行说明

`dindbox/` 是独立的测试仓库，用于构建临时 DinD 容器；镜像和容器默认仍命名为 `dindbox`。完整设计、安全警告和参数说明见 [dindbox-PR.md](dindbox-PR.md)。

## 默认登录

仓库内提供测试用 PEM 密钥对：

```text
dindbox.pem       # 私钥，测试专用
dindbox.pem.pub   # 公钥，构建时写入镜像
```

默认使用密钥登录：

```bash
make ssh
# 等价于：ssh -i dindbox.pem -p 7022 root@127.0.0.1
```

如果从 Linux/macOS 检出仓库，先执行：

```bash
chmod 600 dindbox.pem
```

密码登录仍保留为兜底：用户 `root`，密码 `test`。该密钥和密码只用于隔离测试环境，不要用于生产。

## 默认绑定

`BIND_IP` 默认是 `0.0.0.0`：

| 变量 | 默认值 | 映射 |
|---|---|---|
| `SSH_PORT` | `7022` | `0.0.0.0:7022 -> 容器 22` |
| `HTTP_PORT` | `7080` | `0.0.0.0:7080 -> 容器 80` |
| `HTTPS_PORT` | `7433` | `0.0.0.0:7433 -> 容器 443` |

只从 Docker 宿主机访问时，可以绑定到回环地址：

```bash
make BIND_IP=127.0.0.1 run
```

## 数据卷

`makefile` 中的默认卷：

| 变量 | 默认值 | 容器路径 |
|---|---|---|
| `DATA_VOLUME` | `dindbox-test-data` | `/var/lib/docker` |
| `WORK_VOLUME` | `dindbox-test-work` | `/workspace` |

`make run` 通过 `docker run -v` 使用这两个命名卷。**Docker 会在首次引用时自动创建不存在的命名卷**，Makefile 不预先执行 `docker volume create`。

`make stop`、`make rm`、`make down` 只操作容器，不删除卷。复用相同卷名会保留：

- 内层 Docker 的镜像、容器、网络和相关数据；
- `/workspace` 中的测试文件。

同一个 `DATA_VOLUME` 不能同时挂载给两个 dindbox 容器。重建前先执行 `make down`，确认旧容器已经停止。

测试结束后，用 `make down` 保留现场，或用 `make down-volumes` 移除容器及两个命名卷。删除卷会永久清除内层 Docker 数据和 `/workspace` 中的文件。启动时覆盖了容器名或卷名，清理时传入相同的值：

```bash
make CONTAINER=dindbox-demo DATA_VOLUME=dindbox-demo-data WORK_VOLUME=dindbox-demo-work down-volumes
```

容器存在时，`make down-volumes` 会先核对它实际挂载的卷名。已用 `make down` 移除容器时，也可以用 `make down-volumes` 删除指定卷。旧版本创建的卷会留在 Docker 中，仍可通过原卷名复用。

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

## 镜像内工具

除 DinD 基础环境外，镜像还包含 `git`、`vim`、`nano`、`less`、`jq`、`htop`、`iproute2`、`net-tools`、`bind-tools`、`rsync`、`unzip`、`python3`、`sqlite`、`socat` 等常用排查工具。完整列表见 [dockerfile](dockerfile)。

## Shell 别名与 Git 凭据缓存

镜像会把 `.bash_aliases` 复制到 `/root/.bash_aliases`。root 登录 shell 设为 `/bin/bash`，`/root/.bash_profile` 加载 `/root/.bashrc`，后者再加载 `.bash_aliases`。该文件只放 shell 别名，不放 Git 配置。

Git 凭据缓存由镜像构建阶段设置：

```bash
git config --global credential.helper 'cache --timeout=7200'
```

即凭据在内存中缓存 2 小时；如需调整，在容器内重新执行 `git config --global ...`。

## 安全提醒

镜像使用 `--privileged`、root 密码 `test`，并提交测试用私钥；只允许在隔离测试网络中使用。
