FROM alpine:3.22

RUN apk add --no-cache openssh-client \
    && adduser -D -u 1000 tunnel

USER tunnel

ENTRYPOINT ["ssh", "-i", "/run/secrets/ki_ssh_key", "-p", "24", "-N", "-o", "BatchMode=yes", "-o", "StrictHostKeyChecking=yes", "-o", "UserKnownHostsFile=/run/secrets/known_hosts", "-o", "ExitOnForwardFailure=yes", "-o", "ServerAliveInterval=30", "-o", "ServerAliveCountMax=3", "-L", "0.0.0.0:11435:127.0.0.1:11434", "c2410475136@77.237.53.194"]
