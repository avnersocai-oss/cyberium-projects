# Full Ubuntu Linux target: bash, SSH server, users, file system to explore.
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        openssh-server openssh-client sshpass hydra netcat-openbsd nmap dnsutils \
        bash bash-completion sudo nano vim-tiny less file tree \
        iproute2 iputils-ping net-tools procps curl ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /run/sshd \
    && useradd -m -s /bin/bash student && echo 'student:student' | chpasswd \
    && usermod -aG sudo student \
    && sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
# Some sample files so there is a "file system" to practise on
RUN mkdir -p /home/student/docs /home/student/projects /home/student/logs /srv/share \
    && echo "Welcome to the NetLab Linux server (192.168.1.10)" > /home/student/README.txt \
    && echo "lab notes - educational use only" > /home/student/docs/notes.txt \
    && echo "shared folder" > /srv/share/info.txt \
    && chown -R student:student /home/student
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
EXPOSE 22
ENTRYPOINT ["/entrypoint.sh"]
