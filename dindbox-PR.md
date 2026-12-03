# dindbox：临时 DinD 测试容器

`dindbox` 是一个**仅用于测试**的 Docker-in-Docker 容器构建目录，便于在内网机器上复现独立的 Docker/Swarm 环境。

目录名按用户要求使用 `dindbox`；镜像和容器默认仍命名为 **`dindbox`**，以兼容现有测试环境。日常运行命令和数据卷说明见 [README.md](README.md)。

## 安全警告

该容器故意采用弱安全配置，**不要用于生产或不受信任的网络**：

- 使用 `--privileged` 运行；
- SSH 使用 `root` 账号，密码固定为 `test`；
- 默认绑定 `0.0.0.0`，不限制来源地址；
- 测试用 PEM 私钥 `dindbox.pem` 随仓库提交，任何拿到仓库的人都能登录；
- 容器内 dockerd 不发布 2375/2376 管理端口；
- 不挂载宿主机的 `/var/run/docker.sock`。

只能在隔离的测试网络中使用；测试结束后执行 `make down`。

## 文件

```text
dindbox/
├─ README.md          # 运行速查与数据卷说明
├─ dindbox-PR.md       # 本设计说明
├─ .bash_aliases      # shell 别名，仅用于交互式 bash
├─ dockerfile         # 测试镜像定义
├─ makefile           # 拉取、构建、运行、停止、移除、SSH
├─ .dockerignore      # 构建时不发送私钥和日志
├─ dindbox.pem        # 测试用 RSA 私钥（有意提交）
└─ dindbox.pem.pub    # 测试用公钥，构建时写入 authorized_keys
```

## 前置条件

- Docker 23+，默认使用 BuildKit；
- `make`；
- 当前用户可执行 Docker；如果必须使用 `sudo`，通过 `DOCKER` 变量覆盖；
- 绑定的 IP 必须存在于目标机器上。

## 默认端口

| 变量 | 默认值 | 映射 |
|---|---|---|
| `BIND_IP` | `0.0.0.0` | 绑定地址 |
| `SSH_PORT` | `7022` | `BIND_IP:7022 -> 容器 22` |
| `HTTP_PORT` | `7080` | `BIND_IP:7080 -> 容器 80` |
| `HTTPS_PORT` | `7433` | `BIND_IP:7433 -> 容器 443` |

`BIND_IP=0.0.0.0` 表示监听所有来源；跨机器测试时可以用防火墙限制，或显式覆盖为固定内网 IP：

```bash
make BIND_IP=192.168.3.225 run
```

## 默认密钥登录

镜像构建时会把 `dindbox.pem.pub` 复制到 `/root/.ssh/authorized_keys`，默认支持 PEM 密钥登录：

```bash
make ssh
# 等价于 ssh -i dindbox.pem -p 7022 root@127.0.0.1
```

`SSH_HOST` 默认 `127.0.0.1`，从其他机器访问时覆盖：

```bash
make SSH_HOST=192.168.3.225 ssh
```

在 Linux/macOS 上检出仓库后，如果私钥权限过宽，先执行：

```bash
chmod 600 dindbox.pem
```

密码登录仍保留为兜底：`root` / `test`。密钥和密码都只用于隔离测试环境。

## 构建参数

`make build` 会执行：

```bash
docker build \
  --build-arg SSH_PUBKEY=dindbox.pem.pub \
  -t dindbox:latest \
  .
```

可通过变量替换密钥：

```bash
make SSH_PUBKEY=another-key.pub build
```

`SSH_KEY`、`SSH_PUBKEY`、`SSH_HOST`、`BIND_IP`、端口和卷名都可以在命令行覆盖。

## Dockerfile 行为

- 基础镜像：`docker:29.1.3-dind`；
- 安装常用测试工具：`bash`、`git`、`vim`、`nano`、`less`、`jq`、`htop`、`iproute2`、`net-tools`、`bind-tools`、`rsync`、`unzip`、`python3`、`sqlite`、`socat` 等；
- 设置 root 密码为 `test`；
- 复制 `.bash_aliases` 到 `/root/.bash_aliases`；root 登录 shell 设为 `/bin/bash`，`.bash_profile` 加载 `.bashrc`，`.bashrc` 再加载别名文件；
- 在镜像构建时设置 Git 凭据内存缓存：`credential.helper='cache --timeout=7200'`（2 小时）；
- 写入支持 root + 密码 + 公钥登录的 `sshd_config`；
- 删除基础镜像内预生成的 SSH host key，启动时重新生成；
- 入口脚本同时启动 `dockerd "$@"` 和 `/usr/sbin/sshd -D -e`；
- 容器停止时清理两个子进程；
- `EXPOSE 22 80 443`；2375/2376 继承自基础镜像但不发布；
- `.dockerignore` 排除 `dindbox.pem`，私钥不会进入构建上下文。

## Makefile 变量

| 变量 | 默认值 | 说明 |
|---|---|---|
| `DOCKER` | `docker` | Docker 命令；需要 sudo 时用 `DOCKER='sudo -n docker'` |
| `BASE_IMAGE` | `docker:29.1.3-dind` | 基础镜像 |
| `IMAGE` | `dindbox:latest` | 构建出的镜像 |
| `CONTAINER` | `dindbox` | 容器名 |
| `BIND_IP` | `0.0.0.0` | 端口绑定地址 |
| `SSH_HOST` | `127.0.0.1` | `make ssh` 的连接地址 |
| `SSH_KEY` | `dindbox.pem` | 测试私钥 |
| `SSH_PUBKEY` | `dindbox.pem.pub` | 构建时写入镜像的公钥 |
| `DATA_VOLUME` | `svc-dind-test-data` | 内层 Docker 数据卷 |
| `WORK_VOLUME` | `svc-dind-test-work` | `/workspace` 数据卷 |

目标：`help`、`pull`、`build`、`run`、`stop`、`rm`、`down`、`status`、`logs`、`ssh`。

数据卷的自动创建、复用和清理边界见 [README.md](README.md)。

## 验证

```bash
docker exec dindbox docker version
docker exec dindbox docker info --format '{{.ServerVersion}} {{.Driver}} {{.OperatingSystem}}'
docker exec dindbox sshd -T | grep -E '^(permitrootlogin|passwordauthentication|pubkeyauthentication)'

make ssh
# 容器内执行：docker version
```

## 回滚

```bash
make down
```

只移除容器，不删除数据卷；不会影响宿主机已有的 Docker 服务或其他容器。删除卷属于破坏性操作，需操作者手工确认。
