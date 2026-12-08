# Forensics lab container for the NX "HDD & Memory Analysis" project.
# Debian base + common carvers and Volatility 3. Educational use only.
FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
RUN apt-get update && apt-get install -y --no-install-recommends \
        bash coreutils file zip unzip less nano procps ca-certificates \
        foremost binwalk tcpflow tcpdump testdisk sleuthkit ngrep unar \
        python3 python3-pip python3-venv binutils shellcheck \
    && rm -rf /var/lib/apt/lists/*

# Volatility 3 (modern memory forensics; auto OS detection)
RUN pip3 install --no-cache-dir --break-system-packages volatility3

WORKDIR /cases
CMD ["sleep", "infinity"]
