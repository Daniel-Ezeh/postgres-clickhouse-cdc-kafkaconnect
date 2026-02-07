FROM mcr.microsoft.com/devcontainers/python:3.11-bullseye

# Install PostgreSQL client tools (optional, if you want to interact with PostgreSQL from your app container)
RUN apt-get update && apt-get install -y postgresql-client

# Install Firefox + Geckodriver + core X11 deps
RUN apt-get update && apt-get install -y \
        firefox-esr \
        wget \
        libnss3 \
        libx11-xcb1 \
        libdbus-glib-1-2 \
        libgtk-3-0 \
        libxrender1 \
        xvfb && \
    rm -rf /var/lib/apt/lists/*

# Install geckodriver
RUN GECKODRIVER_VERSION=$(wget -qO- https://api.github.com/repos/mozilla/geckodriver/releases/latest | \
        grep '"tag_name":' | sed -E 's/.*"v([^"]+)".*/\1/') && \
    wget -q "https://github.com/mozilla/geckodriver/releases/download/v${GECKODRIVER_VERSION}/geckodriver-v${GECKODRIVER_VERSION}-linux64.tar.gz" && \
    tar -xzf geckodriver-v${GECKODRIVER_VERSION}-linux64.tar.gz -C /usr/local/bin && \
    rm geckodriver-v${GECKODRIVER_VERSION}-linux64.tar.gz

# Set up your environment (optional)
ENV PYTHONUNBUFFERED 1
