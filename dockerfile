# Test-only Docker-in-Docker image with SSH access.
# The root password and committed test key are intentionally weak; do not use in production.
FROM docker:29.1.3-dind

ARG SSH_PUBKEY=dindbox.pem.pub

RUN apk add --no-cache \
        bash \
        bash-completion \
        bind-tools \
        ca-certificates \
        coreutils \
        cronie \
        curl \
        file \
        git \
        git-bash-completion \
        grep \
        gzip \
        htop \
        iproute2 \
        jq \
        just \
        less \
        make \
        nano \
        net-tools \
        openssh-client \
        openssh-server \
        openssl \
        procps \
        python3 \
        rrsync \
        rsync \
        shadow \
        socat \
        sqlite \
        tar \
        tzdata \
        unzip \
        vim \
        wget \
    && echo 'root:test' | chpasswd \
    && mkdir -p /run/sshd /root/.ssh \
    && chmod 700 /root/.ssh \
    && ssh-keygen -A

COPY ${SSH_PUBKEY} /root/.ssh/authorized_keys
RUN chmod 600 /root/.ssh/authorized_keys

COPY .bash_aliases /root/.bash_aliases
RUN chmod 0644 /root/.bash_aliases \
    && touch /root/.bashrc /root/.bash_profile \
    && printf '%s\n' \
        '[ -f ~/.bash_aliases ] && . ~/.bash_aliases' \
        '[ -r /etc/bash/bash_completion.sh ] && . /etc/bash/bash_completion.sh' \
        "PS1='\\[\\e[32m\\]\\u@\\h\\[\\e[0m\\]:\\[\\e[34m\\]\\w\\[\\e[0m\\]\\\$ '" \
        >> /root/.bashrc \
    && printf '\n[ -f ~/.bashrc ] && . ~/.bashrc\n' >> /root/.bash_profile \
    && usermod -s /bin/bash root \
    && git config --global credential.helper 'cache --timeout=7200' \
    && git config --global color.ui auto

RUN printf '%s\n' \
        'Port 22' \
        'PermitRootLogin yes' \
        'PasswordAuthentication yes' \
        'KbdInteractiveAuthentication no' \
        'PubkeyAuthentication yes' \
        'AuthorizedKeysFile .ssh/authorized_keys' \
        'Subsystem sftp internal-sftp' \
        > /etc/ssh/sshd_config

COPY dindbox-entrypoint.sh /usr/local/bin/dindbox-entrypoint.sh
RUN chmod 0755 /usr/local/bin/dindbox-entrypoint.sh

EXPOSE 22 80 443
ENTRYPOINT ["/usr/local/bin/dindbox-entrypoint.sh"]
