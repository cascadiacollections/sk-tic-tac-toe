ARG VARIANT="6.4"
FROM swift:${VARIANT}-jammy

# Install necessary dependencies
RUN apt-get update && export DEBIAN_FRONTEND=noninteractive \
    && apt-get -y install --no-install-recommends \
        git \
        curl \
        wget \
        unzip \
        libgd3 \
        libpng16-16 \
        libxkbcommon0 \
        libxkbcommon-x11-0 \
        build-essential \
        ca-certificates \
        gnupg \
        lsb-release \
    && apt-get autoremove -y && apt-get clean -y && rm -rf /var/lib/apt/lists/*

# Create non-root user
ARG USERNAME=vscode
ARG USER_UID=1000
ARG USER_GID=$USER_UID

RUN groupadd --gid $USER_GID $USERNAME \
    && useradd --uid $USER_UID --gid $USER_GID -m $USERNAME \
    && apt-get update \
    && apt-get install -y sudo \
    && echo $USERNAME ALL=\(root\) NOPASSWD:ALL > /etc/sudoers.d/$USERNAME \
    && chmod 0440 /etc/sudoers.d/$USERNAME

# Set up Swift environment
RUN echo "export PATH=/usr/bin:$PATH" >> /home/$USERNAME/.bashrc \
    && echo "export LANG=en_US.UTF-8" >> /home/$USERNAME/.bashrc

# Tool versions are pinned: building either tool's default branch breaks whenever it
# moves past the toolchain above (SwiftLint's main needs Foundation's URL.DirectoryHint,
# which Swift 5.10 lacks). swift-format's major tracks Swift's (604 is Swift 6.4).
ARG SWIFTLINT_VERSION=0.65.1
ARG SWIFT_FORMAT_VERSION=604.0.0

# Install SwiftLint
RUN git clone --depth 1 --branch ${SWIFTLINT_VERSION} https://github.com/realm/SwiftLint.git /tmp/SwiftLint \
    && cd /tmp/SwiftLint \
    && swift build -c release \
    && mv .build/release/swiftlint /usr/local/bin/ \
    && cd / \
    && rm -rf /tmp/SwiftLint

# Install swift-format
RUN git clone --depth 1 --branch ${SWIFT_FORMAT_VERSION} https://github.com/swiftlang/swift-format.git /tmp/swift-format \
    && cd /tmp/swift-format \
    && swift build -c release \
    && mv .build/release/swift-format /usr/local/bin/ \
    && cd / \
    && rm -rf /tmp/swift-format

# Install useful development tools
RUN apt-get update && export DEBIAN_FRONTEND=noninteractive \
    && apt-get -y install --no-install-recommends \
        vim \
        nano \
        tree \
        htop \
        jq \
        shellcheck \
    && apt-get autoremove -y && apt-get clean -y && rm -rf /var/lib/apt/lists/*

# Switch to non-root user
USER $USERNAME

# Create workspace directory
RUN mkdir -p /home/$USERNAME/workspace

# Set default working directory
WORKDIR /home/$USERNAME/workspace