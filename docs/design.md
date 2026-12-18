# dindbox 设计说明

日常操作见 [README](../README.md)。

## 运行与状态

外层 Docker 负责构建镜像和启动特权容器。dindbox 在容器内运行自己的 `dockerd` 和 `sshd`，内层 Docker CLI 默认使用容器内的 Unix 套接字。`make run` 发布 SSH、HTTP 和 HTTPS 端口，并挂载内层 Docker 数据卷和工作卷。

`/var/lib/docker` 和 `/workspace` 各用一个命名卷，生命周期独立于容器。`make down` 移除容器并保留卷。`make down-volumes` 在容器存在时核对这两个挂载，成功移除容器后再删除指定的卷。用法见 [保留或清空测试环境](../README.md#保留或清空测试环境)。

同一宿主机可运行多个实例：`PREFIX` 为容器名、hostname 和命名卷添加前缀（如 `PREFIX=lab1` 生成 `lab1-dindbox`、`lab1-dindbox-test-data`、`lab1-dindbox-test-work`）；`PORT_BASE` 默认 `7000`，按 `+22`、`+80`、`+433` 计算 SSH、HTTP 和 HTTPS 端口。前缀只允许小写字母、数字和连字符，长度不超过 55；`PORT_BASE` 范围 `1..65102`。各实例共用 `dindbox:latest` 镜像，通过各自的命名卷隔离内层 Docker 状态，单个端口变量仍可显式覆盖。

## 镜像构建

- [Dockerfile](../dockerfile) 的 `FROM` 定义基础镜像，`make pull` 从同一行读取镜像名。`make build` 使用 `SSH_PUBKEY` 将公钥写入 `/root/.ssh/authorized_keys`。[.dockerignore](../.dockerignore) 将仓库自带的测试私钥排除在构建上下文之外。
- 镜像提供 Bash（含 `bash-completion` 和 `git-bash-completion`）、OpenSSH、Git、Python、jq、just、Vim、coreutils、cronie、rsync/rrsync、grep、tree，以及 GNU/完整版常用命令和网络诊断工具（`sed`、`gawk`、`findutils`、`diffutils`、`patch`、`util-linux`、压缩/归档和网络工具）；`cronie` 提供 `/etc/cron.d` 目录与 `crond`。
- 构建时使用 `ssh-keygen -A` 生成 SSH 主机密钥，容器重建时沿用同一镜像中的主机密钥。
- root 使用 Bash 登录，`.bash_profile` 加载 `.bashrc`，后者加载补全框架、彩色提示符和 [.bash_aliases](../.bash_aliases)（含 `ls`、`ll`、`grep` 颜色别名）。Git 的 `credential.helper` 在构建时设为 `cache --timeout=7200`，凭据在内存中缓存两小时；`color.ui` 设为 `auto`。

## 启动与退出

[入口脚本](../dindbox-entrypoint.sh) 作为容器的主进程运行。它在启动时清除残留的 Docker PID 文件，然后在后台运行 `dockerd`、`sshd` 和前台模式的 `crond`。Makefile 传入的 `REGISTRY_MIRRORS` 参数在这里交给内层 `dockerd`。

脚本每两秒检查三个子进程。如果其中一个退出，或容器主进程收到 `TERM`、`INT`，脚本会向三个子进程发送终止信号，退出前等待 `sshd`。

## 维护验证

在默认容器启动后，可从宿主机确认内层 Docker、存储驱动和 SSH 配置。

```bash
docker exec dindbox docker version
docker exec dindbox docker info --format '{{.ServerVersion}} {{.Driver}} {{.OperatingSystem}}'
docker exec dindbox sshd -T | grep -E '^(permitrootlogin|passwordauthentication|pubkeyauthentication) '
```

最后用 `make ssh` 登录，在 SSH 会话中运行 `docker info`，确认通过日常入口也能访问内层 Docker。验证多实例时，对操作命令传入相同的 `PREFIX` 和 `PORT_BASE`（`ssh` 需要相同的 `PORT_BASE`，其余容器操作只需要相同的 `PREFIX`）。
