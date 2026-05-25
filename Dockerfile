FROM steamcmd/steamcmd:latest

# Install runtime dependencies for DayZ Linux server
RUN dpkg --add-architecture i386 \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        curl \
        lib32gcc-s1 \
        libcurl4 \
        libcurl4-openssl-dev \
        procps \
        tzdata \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Create unprivileged steam user
RUN useradd -m -u 1000 -s /bin/bash steam || true

USER steam
WORKDIR /home/steam

ENV GAME=dayz
ENV APPID=223350

# Server install & profile directories
RUN mkdir -p \
    /home/steam/dayz \
    /home/steam/profile \
    /home/steam/battleye \
    /home/steam/mods

# Pre-warm SteamCMD to download latest steamcmd binary
RUN steamcmd +quit

# Copy scripts
COPY --chown=steam:steam scripts/start.sh /home/steam/start.sh
COPY --chown=steam:steam scripts/update.sh /home/steam/update.sh
RUN chmod +x /home/steam/start.sh /home/steam/update.sh

# Ports
# Game port + 3 consecutive ports (UDP) — must match PORT env var
EXPOSE 2302/udp
EXPOSE 2303/udp
EXPOSE 2304/udp
EXPOSE 2305/udp
# Steam master/VAC
EXPOSE 8766/udp
EXPOSE 27016/udp
# RCON (TCP, optional)
EXPOSE 2310/tcp

# Volume mount points — bind-mount or named volume these in production
VOLUME ["/home/steam/dayz", "/home/steam/profile", "/home/steam/mods", "/home/steam/battleye"]

ENTRYPOINT ["/home/steam/start.sh"]
