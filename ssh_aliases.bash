alias ssh="sshc && ssh"

__ssh_pick_endpoint() {
    local ep port extra
    local candidate
    local -a spinner=('-' '\' '/')
    local spinner_idx=0
    local line_drawn=0

    __ssh_selected_endpoint=""
    trap '(( line_drawn )) && printf "\r\033[2K" >&2; trap - INT TERM; return 130' INT TERM

    while true; do
        for candidate in "$@"; do
            IFS=':' read -r ep port extra <<< "$candidate"
            port=${port:-22}

            timeout 1 bash -c ":</dev/tcp/$ep/$port" &>/dev/null && {
                (( line_drawn )) && printf '\r\033[2K' >&2
                trap - INT TERM
                __ssh_selected_endpoint="$ep:$port:$extra"
                printf 'Selected endpoint: %s\n' "$ep:$port" >&2
                return 0
            }
        done

        printf '\r%s No endpoints are available, waiting..' "${spinner[spinner_idx]}" >&2
        line_drawn=1
        spinner_idx=$(((spinner_idx + 1) % ${#spinner[@]}))

        sleep 1
    done
}

__ssh_connect_machine() {
    local name="$1"
    local user="$2"
    local opts="$3"
    local endpoints_str="$4"
    shift 4

    local selected ep port extra pick_rc
    local -a endpoints
    read -ra endpoints <<< "$endpoints_str"

    __ssh_pick_endpoint "${endpoints[@]}"
    pick_rc=$?
    [ $pick_rc -eq 130 ] && return 130
    [ $pick_rc -ne 0 ] && {
        echo "No reachable endpoint for $name" >&2
        return $pick_rc
    }

    selected="$__ssh_selected_endpoint"
    IFS=':' read -r ep port extra <<< "$selected"

    if [ $# -gt 0 ]; then
        local remote_cmd remote_payload
        if [ $# -eq 1 ]; then
            remote_cmd="$1"
        else
            printf -v remote_cmd '%q ' "$@"
            remote_cmd="${remote_cmd% }"
        fi
        printf -v remote_payload '%q' "$remote_cmd"
        ssh -t -p "$port" $opts ${extra} ${user:+$user@}$ep "exec bash --noprofile --norc -c $remote_payload"
    else
        ssh -p "$port" $opts ${extra} ${user:+$user@}$ep
    fi
}

__ssh_generate_functions() {
    local entry name user opts endpoints_str

    for entry in "${SSH_MACHINES[@]}"; do
        IFS='|' read -r name user opts endpoints_str <<< "$entry"

        eval "
        $name() {
            __ssh_connect_machine ${name@Q} ${user@Q} ${opts@Q} ${endpoints_str@Q} \"\$@\"
        }
        "
    done
}

fusermount_until_success() {
    local mountpoint="$1"
    local timeout="${2:-90}"  # Default timeout: 90 seconds
    local start_time=$(date +%s)

    while true; do
        if fusermount3 -u "$mountpoint" 2>/dev/null; then
            return 0
        else
            echo "Failed, retrying.."
        fi

        local now=$(date +%s)
        if (( now - start_time >= timeout )); then
            echo "Timeout reached while trying to unmount: $mountpoint" >&2
            return 1
        fi

        sleep 0.5
    done
}

cifsattach() {
  local name=""
  local ip=""
  local share="Public"
  local username=""
  local domain=""
  local password=""

  while [[ $# -gt 0 ]]; do
    case $1 in
      -n|--name)
        name="$2"
        shift 2
        ;;
      -i|--ip)
        ip="$2"
        shift 2
        ;;
      -s|--share)
        share="$2"
        shift 2
        ;;
      -u|--username)
        username="$2"
        shift 2
        ;;
      -d|--domain)
        domain="$2"
        shift 2
        ;;
      -P|--password)
        password="$2"
        shift 2
        ;;
      *)
        echo "Unknown option: $1" >&2
        return 1
        ;;
    esac
  done

  if [[ -z "$ip" || -z "$username" || -z "$password" ]]; then
    echo "Usage: cifsattach -i ip -u username -P password [-d domain] [-s share] [-n name]"
    return 1
  fi

  local mountpoint
  if [[ -z "$name" ]]; then
    mountpoint=$(mktemp -d /tmp/cifs.XXXXXX)
  else
    mountpoint="/tmp/$name"
    mkdir -p "$mountpoint"
  fi

  echo "Mounting //$ip/$share to $mountpoint..."

  local opts="username=$username,password=$password,uid=1000,gid=1000"
  [[ -n "$domain" ]] && opts+=",domain=$domain"

  if sudo mount -t cifs "//$ip/$share" "$mountpoint" -o "$opts"; then
    echo "Mounted at $mountpoint"
    echo "Press Enter to unmount..."
    read -r _
    sudo umount "$mountpoint" || echo "Failed to unmount CIFS!"
  else
    echo "Failed to mount CIFS share!"
  fi

  rmdir "$mountpoint" || echo "Failed to clean up mount point!"
}

ncifsattach() {
  local name=""
  local ip=""
  local share="Public"
  local username=""
  local domain=""
  local password=""

  while [[ $# -gt 0 ]]; do
    case $1 in
      -n|--name)
        name="$2"
        shift 2
        ;;
      -i|--ip)
        ip="$2"
        shift 2
        ;;
      -s|--share)
        share="$2"
        shift 2
        ;;
      -u|--username)
        username="$2"
        shift 2
        ;;
      -d|--domain)
        domain="$2"
        shift 2
        ;;
      -P|--password)
        password="$2"
        shift 2
        ;;
      *)
        echo "Unknown option: $1" >&2
        return 1
        ;;
    esac
  done

  if [[ -z "$ip" || -z "$username" || -z "$password" ]]; then
    echo "Usage: ncifsattach -i ip -u username -P password [-d domain] [-s share] [-n name]"
    return 1
  fi

  local mountpoint
  if [[ -z "$name" ]]; then
    mountpoint=$(mktemp -d /tmp/cifs.XXXXXX)
  else
    mountpoint="/tmp/$name"
    mkdir -p "$mountpoint"
  fi

  echo "Mounting //$ip/$share to $mountpoint..."

  local opts="username=$username,password=$password,uid=1000,gid=1000"
  [[ -n "$domain" ]] && opts+=",domain=$domain"

  if sudo mount -t cifs "//$ip/$share" "$mountpoint" -o "$opts"; then
    echo "Mounted at $mountpoint"
    sh -c "nautilus \"$mountpoint\" > /dev/null 2>&1" &
    disown
    echo "Press Enter to unmount..."
    read -r _
    sudo umount "$mountpoint" || echo "Failed to unmount CIFS!"
  else
    echo "Failed to mount CIFS share!"
  fi

  rmdir "$mountpoint" || echo "Failed to clean up mount point!"
}

sshfsattach() {
  __sshfs_attach sshfsattach "$@"
}

nsshfsattach() {
  __sshfs_attach nsshfsattach "$@"
}

__sshfs_attach() (
  local caller=$1 root="$HOME/mnt" target= name= port= remote= gid
  local probe=0
  local -a opts
  shift

  while (( $# )); do
    case $1 in
      -n|--name|-p|--port)
        if [[ -z ${2:-} || $2 == -* ]]; then
          printf '%s: %s requires a value\n' "$caller" "$1" >&2
          return 2
        fi
        case $1 in
          -n|--name) name=$2 ;;
          -p|--port) port=$2 ;;
        esac
        shift 2
        ;;
      *)
        if [[ $1 == -* || -n $remote ]]; then
          printf '%s: unexpected argument: %s\n' "$caller" "$1" >&2
          return 2
        fi
        remote=$1
        shift
        ;;
    esac
  done

  if [[ -z $remote ]]; then
    printf 'Usage: %s [-n name] [-p port] user@host:/remote/path\n' "$caller" >&2
    return 2
  fi
  if [[ -n $name && ( ! $name =~ ^[A-Za-z0-9._-]+$ || $name == .* ) ]]; then
    printf '%s: invalid mount name: %s\n' "$caller" "$name" >&2
    return 2
  fi
  if [[ -n $port && ! $port =~ ^[0-9]{1,5}$ ]]; then
    printf '%s: invalid port: %s\n' "$caller" "$port" >&2
    return 2
  fi
  gid=$(id -g) || return 1
  opts=(-o "reconnect,uid=$UID,gid=$gid,compression=yes,ServerAliveInterval=15,ServerAliveCountMax=3")
  [[ $caller != sshfsattach ]] || opts+=(-o allow_other,default_permissions)
  [[ -z $port ]] || opts+=(-p "$port")

  if [[ -L $root ]] || ! mkdir -p -- "$root" || [[ -L $root || ! -O $root ]]; then
    printf '%s: expected a directory you own, not a symlink: %s\n' "$caller" "$root" >&2
    return 1
  fi
  mountpoint -q -- "$root" || probe=$?
  if (( probe != 32 )); then
    printf '%s: refusing to use an active or unverifiable mount directory: %s\n' "$caller" "$root" >&2
    return 1
  fi

  trap '__sshfs_cleanup "$?"; exit "$?"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP

  if [[ -n $name ]]; then
    # No -p: atomically refuse an existing path, including a mount or symlink.
    mkdir -m 700 -- "$root/$name" || return 1
    target="$root/$name"
  else
    target=$(mktemp -d -- "$root/sshfs.XXXXXX") || return 1
  fi

  printf 'Mounting %s at %s...\n' "$remote" "$target"
  if ! sshfs "$remote" "$target" "${opts[@]}"; then
    printf 'Failed to mount %s\n' "$remote" >&2
    return 1
  fi
  printf 'Mounted at %s\n' "$target"
  if [[ $caller == nsshfsattach ]]; then
    nautilus "$target" </dev/null >/dev/null 2>&1 &
    disown "$!"
  fi
  printf 'Press Enter to unmount...\n'
  read -r _ || :
)

__sshfs_cleanup() {
  local status=$1 probe=0
  trap '' INT TERM HUP
  if [[ -n $target ]]; then
    mountpoint -q -- "$target" || probe=$?
    case $probe in
      0)
        if ! fusermount_until_success "$target"; then
          printf 'Failed to unmount SSHFS; leaving mount directory in place: %s\n' "$target" >&2
          return 1
        fi
        ;;
      32) ;; # Not mounted, including after an eject in Nautilus.
      *)
        printf 'Could not verify mount state; leaving mount directory in place: %s\n' "$target" >&2
        return 1
        ;;
    esac
    rmdir -- "$target" || return 1
  fi
  # Other sessions or user files can keep ~/mnt populated; never recurse.
  if [[ ! -L $root && -d $root && -O $root ]]; then
    rmdir --ignore-fail-on-non-empty -- "$root" || [[ ! -e $root ]] || return 1
  fi
  return "$status"
}

# SSH-Agent
export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"

sshc() {
    if [ -S "$SSH_AUTH_SOCK" ]; then
        if [ "$(ssh-add -l)" == "The agent has no identities." ]; then
            ssh-add
            echo "SSH agent identities added."
        fi
    fi
}

# Insecure
alias cssh='ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR'
alias csftp="sftp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"

if [ "${gnupg_SSH_AUTH_SOCK_by:-0}" -ne $$ ];
    then   export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)";
fi

if [[ -t 0 ]] && command -v gpg-connect-agent >/dev/null 2>&1; then
    gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1
fi

if command -v okc-gpg >/dev/null 2>&1; then
    eval $(okc-ssh-agent) >/dev/null 2>&1
fi
