# NetLab SSH node: tiny Alpine Linux running only OpenSSH on port 22.
# User, password and access mode come from lab/nodes/env/nodeXX.env.
FROM alpine:3.20
RUN apk add --no-cache openssh bash iproute2 \
    && ln -sf /bin/bash /bin/rbash          # bash started as "rbash" = restricted shell
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
EXPOSE 22
ENTRYPOINT ["/entrypoint.sh"]
