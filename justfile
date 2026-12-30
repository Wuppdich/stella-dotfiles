set unstable
set lists

[default]
[private]
default:
    @just --list

NIX_CURRENT_SYSTEM := "/run/current-system/"
HOST := "$(hostname)"
LATEST_COMMIT_HASH := "$(git rev-parse --short main)"
LATEST_COMMIT_FOLDER := "commit-" + LATEST_COMMIT_HASH
TMP_DIR := "/tmp/just-nix/"
GIT_CLONE_PATH := TMP_DIR + LATEST_COMMIT_FOLDER
PROFILE_ARG(PROFILE) := PROFILE && '--profile-name ' + PROFILE

update *INPUTS:
    nix flake update {{ INPUTS }} --commit-lock-file \
        --commit-lockfile-summary "flake update{{ INPUTS && ' ' + INPUTS }}"

[private]
@flake-path-info PATH TARGET:
    nix path-info --derivation \
        {{ PATH }}#nixosConfigurations.{{ TARGET }}.config.system.build.toplevel

[private]
git-clone-to-tmp:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ ! -d {{ GIT_CLONE_PATH }} ]; then
        git clone --branch=main ./ {{ GIT_CLONE_PATH }}
    fi

# evaluates flake system output of TARGET (default $(localhost)) and shows the full system derivation
derivation TARGET=HOST:
    #!/usr/bin/env bash
    set -euo pipefail
    echo evaluating flake...
    FLAKE_PATH=$(just flake-path-info . {{ TARGET }})
    echo processing and displaying derivation...
    nix derivation show --recursive $FLAKE_PATH \
    | rich - --json --force-terminal \
    | less

# evaluates flake system output of TARGET (default $(localhost))
eval TARGET=HOST:
    just flake-path-info . {{ TARGET }}

# evaluates all machines
full-eval:
    just flake-path-info . coulon
    just flake-path-info . egg
    just flake-path-info . elster
    just flake-path-info . pyrit
    just flake-path-info . rabe

# launches nix repl shell of TARGET output
repl TARGET=HOST:
    nix repl .#nixosConfigurations.{{ TARGET }}

# compares derivation of the latest commit in the main branch to derivation of current worktree
diff TARGET=HOST: git-clone-to-tmp
    #!/usr/bin/env bash
    set -euo pipefail
    current=$(just flake-path-info {{ GIT_CLONE_PATH }} {{ TARGET }})
    prev=$(just flake-path-info . {{ TARGET }})
    lix diff $current $prev | less

# compares current system to derivation of current worktree
diff-system TARGET=HOST:
    #!/usr/bin/env bash
    set -euo pipefail
    current=$(nix path-info --derivation {{ NIX_CURRENT_SYSTEM }})
    prev=$(just flake-path-info . {{ TARGET }})
    lix diff $current $prev | less

# just build flake output TARGET (default $(localhost))
build TARGET=HOST:
    just rebuild build {{ TARGET }}

# switch system to flake output of current hostname
switch PROFILE=[]:
    sudo just rebuild switch {{ HOST }} . {{ PROFILE_ARG(PROFILE) }}

# switch system to flake ouput of current hostname, but don't create a boot entry
test PROFILE=[]:
    sudo just rebuild test {{ HOST }} . {{ PROFILE_ARG(PROFILE) }}

# build flake ouput of current system and assign it to a boot entry
boot PROFILE=[]:
    sudo just rebuild boot {{ HOST }} . {{ PROFILE_ARG(PROFILE) }}

# deploy flake ouput TARGET on host DESTINATION
deploy TARGET DESTINATION:
    echo "### NOM EATS THE SUDO PROMPT! ENTER BLINDLY! ###"
    just rebuild switch {{ TARGET }} "." \
        --target-host {{ DESTINATION }} \
        --use-substitutes \
        --sudo --ask-sudo-password

[private]
rebuild VERB TARGET FLAKE_PATH="." *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    nixos-rebuild {{ VERB }} \
        --flake {{ FLAKE_PATH }}#{{ TARGET }} \
        {{ ARGS }} \
        --log-format internal-json \
        |& nom --json

# prints code stats
stats *ARGS:
    scc \
        --dryness \
        --no-cocomo \
        --no-complexity \
        --avg-wage 84945 \
        {{ ARGS }}

# print per file code stats
file-stats *ARGS="": (stats "--by-file" + ARGS)

# update sops secrets with new keys
update-secrets:
    cd secrets && sops updatekeys $(find . -type f -regex ".*\/[a-zA-Z0-9-]+\.ya?ml")

# clean up the nix-store by collecting garbage and linking duplicates
clean-store:
    sudo nix-collect-garbage --delete-older-than 7d
    sudo nix store optimise

# fix nix store
fix-store:
    sudo nix-store --verify --check-contents --repair
