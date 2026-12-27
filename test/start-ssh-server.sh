#!/usr/bin/env bash
# Starts an SSH server for the Test workflow on the runner itself. It listens on
# 127.0.0.1 only, accepts one key made for this run, and is gone with the runner.
set -euo pipefail

HOST=127.0.0.1
PORT=2222
SERVER_DIR="$RUNNER_TEMP/ssh-server"

mkdir -p "$SERVER_DIR"
ssh-keygen -q -t ed25519 -N '' -C '' -f "$SERVER_DIR/host_key"
ssh-keygen -q -t ed25519 -N '' -C test-run -f "$SERVER_DIR/login_key"

# The runner prints the inputs of every step, so hide the key before it is one.
while IFS= read -r line; do
  echo "::add-mask::$line"
done < "$SERVER_DIR/login_key"

cat > "$SERVER_DIR/sshd_config" <<EOF
ListenAddress $HOST
Port $PORT
HostKey $SERVER_DIR/host_key
PidFile $SERVER_DIR/sshd.pid
AuthorizedKeysFile $SERVER_DIR/login_key.pub
AllowUsers $(id -un)
PasswordAuthentication no
KbdInteractiveAuthentication no
# sshd runs without root here, and the runner's folders are writable by others.
UsePAM no
StrictModes no
Subsystem sftp internal-sftp
EOF
/usr/sbin/sshd -f "$SERVER_DIR/sshd_config" -E "$SERVER_DIR/sshd.log"

# Plesk's restart file goes in a tmp folder that exists before the first deploy.
mkdir -p ~/deployer/tmp ~/deployer-ship

{
  echo "host=$HOST"
  echo "port=$PORT"
  echo "username=$(id -un)"
  echo "private-key<<END_OF_KEY"
  cat "$SERVER_DIR/login_key"
  echo "END_OF_KEY"
} >> "$GITHUB_OUTPUT"
