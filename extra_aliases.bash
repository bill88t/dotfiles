alias nht='doujinshi-dl --no-html -t $(getconf _NPROCESSORS_ONLN) --id'

tempvenv() {
    local venv_dir
    venv_dir=$(mktemp -d -t tempvenv-XXXXXX)
    echo "Created temporary venv directory $venv_dir"
    python -m venv "$venv_dir"
    echo "Setup complete"

    (source "$venv_dir/bin/activate" && bash --rcfile <(cat ~/.bashrc; echo 'PS1="('$venv_dir') $PS1"'))

    if [[ -d "$venv_dir" && -f "$venv_dir/bin/activate" ]]; then
        echo "Cleaning up.."
        rm -rf "$venv_dir"
    else
        echo "Warning: Skipping removal, unexpected venv path: $venv_dir"
    fi
}

alias lsgovernor="cat /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor"

cpu_freqs() {
  for cpu in /sys/devices/system/cpu/cpu[0-9]*; do
    core=$(basename "$cpu")
    freq=$(<"$cpu/cpufreq/scaling_cur_freq")
    printf "%s: %.1f MHz\n" "$core" "$(bc <<< "scale=1; $freq / 1000")"
  done
}

alias jf="journalctl -f"

jb() {
    local -a jargs=(-b)
    [[ "$1" == "-b" ]] && shift
    if [[ -n "$1" && "$1" =~ ^-[0-9]+$ ]]; then
        jargs+=("$1")
        shift
    fi
    journalctl "${jargs[@]}" --no-pager "$@" | "${PAGER}"
}

function ju() {
    if [ $# -eq 0 ]; then
        echo "No unit specified!"
        return
    fi
    journalctl -u $1 | $PAGER
}

mv_subdirfiles_to_pwd() {
    local cwd
    cwd=$(realpath .)

    # Safety filter
    local depth=$(( $(tr -cd '/' <<< "$cwd" | wc -c) ))
    if (( depth < 3 )); then
        echo "ERROR: Directory too shallow ($cwd) — likely unsafe." >&2
        read -rp "Type 'yes' to continue: " confirm
        [[ "$confirm" == "yes" ]] || return 1
    fi

    # Check for files to move
    if ! find . -mindepth 2 -type f -print -quit | grep -q .; then
        echo "No files found in subdirectories." >&2
        return 0
    fi

    echo "Dry run: would move the following files to $cwd"
    find . -mindepth 2 -type f -exec printf '  %s\n' {} +
    echo
    read -rp "Proceed with actual move? (yes/no) " confirm
    [[ "$confirm" == "yes" ]] || { echo "Aborted."; return 0; }

    # Move files with collision handling
    find . -mindepth 2 -type f | while IFS= read -r f; do
        local base target name ext n
        base=$(basename "$f")

        if [[ "$base" == *.* && "$base" != .* ]]; then
            name="${base%.*}"
            ext="${base##*.}"
        elif [[ "$base" == .*.* ]]; then
            # Hidden file with extension (e.g., .git.txt)
            name="${base%.*}"
            ext="${base##*.}"
        else
            # No extension or just hidden file
            name="$base"
            ext=""
        fi

        target="$cwd/$base"
        n=1
        while [[ -e "$target" ]]; do
            if [[ -n "$ext" ]]; then
                target="$cwd/${name} (${n}).${ext}"
            else
                target="$cwd/${name} (${n})"
            fi
            ((n++))
        done

        mv "$f" "$target"
    done

    echo "Done: All subdirectory files safely moved into $cwd."
    find . -type d -empty -delete
    echo "Cleanup: Removed all subdirs."
}

alias wifipass='nmcli dev wifi show-password'

alias lswakeups='grep . /sys/bus/usb/devices/*/power/wakeup'

alias mdl="megatools dl"

nopen() {
    sh -c "nautilus \"$1\" > /dev/null 2>&1" &
    disown
}

dopen() {
    dolphin "${1:-$PWD}" >/dev/null 2>&1 &
    disown
}

# alias kml="kemono-scraper --cookie ~/git/dotfiles/cookies.txt --link"
alias kml="kemono-scraper --link"

alias cookies="yt-dlp --cookies cookies.txt --cookies-from-browser firefox"

zcomp() {
  if [ $# -eq 0 ]; then
    echo "Usage: zcomp file_or_dir1 [file_or_dir2 ...]"
    return 1
  fi

  set -o pipefail

  for item in "$@"; do
    if [ -f "$item" ]; then
      # Regular file
      zstd -20 --ultra -T0 --long=31 -- "$item"
      if [ $? -eq 0 ]; then
        echo "Successfully compressed file $item, removing original"
        rm -- "$item"
      else
        echo "Failed to compress file $item, keeping original"
      fi
    elif [ -d "$item" ]; then
      # Directory - create a tar.zst archive
      output_file="${item%/}.tar.zst"
      if tar -cf - -- "$item" | zstd -20 --ultra -T0 --long=31 > "$output_file"; then
        echo "Successfully compressed directory $item to $output_file, removing original"
        rm -r -- "$item"
      else
        echo "Failed to compress directory $item, keeping original"
        rm -f -- "$output_file"
      fi
    else
      echo "Warning: $item is not a file or directory, skipping"
    fi
  done
}

zarchive() {
  if [ $# -lt 2 ]; then
    echo "Usage: zarchive archive_name.tar.zst file_or_dir1 [file_or_dir2 ...]"
    return 1
  fi

  set -o pipefail

  output_file="$1"
  shift

  # Store original files in an array for later removal
  original_items=("$@")

  # Create a tar archive and pipe it to zstd
  if tar -cf - -- "$@" | zstd -20 --ultra -T0 --long=31 > "$output_file"; then
    echo "Successfully created compressed archive $output_file, removing original files/directories"
    rm -r -- "${original_items[@]}"
    return 0
  else
    echo "Failed to create compressed archive, keeping original files/directories"
    rm -f -- "$output_file"
    return 1
  fi
}

zextract() {
  if [ $# -ne 1 ]; then
    echo "Usage: zextract archive_name.tar.zst"
    return 1
  fi

  archive_file="$1"

  if [ ! -f "$archive_file" ]; then
    echo "Error: File '$archive_file' does not exist."
    return 1
  fi

  set -o pipefail

  # Extract using zstd -> tar
  if zstd -d -c --long=31 -- "$archive_file" | tar -xf -; then
    echo "Successfully extracted archive $archive_file, removing archive file"
    rm -- "$archive_file"
    return 0
  else
    echo "Failed to extract archive $archive_file, keeping archive file"
    return 1
  fi
}

alias tiny_rsync='rsync --whole-file --info=progress2 -zaHAX --safe-links --delete-delay --delay-updates --timeout=600'
alias best_rsync='rsync --info=progress2 -zaHAX --safe-links --delete-delay --delay-updates --timeout=600'

pchain() {
    local pid="$1"
    if [[ -z $pid || ! $pid =~ ^[0-9]+$ ]]; then
        echo "Usage: pchain PID" >&2
        return 2
    fi

    # Print header
    printf "%-8s | %s\n" "PID" "Name"
    printf "%s\n" "--------+----------------"

    while [[ $pid != 0 ]]; do
        local name ppid

        if [[ -r /proc/$pid/comm ]]; then
            name=$(head -c -1 /proc/$pid/comm 2>/dev/null)
            [[ -n $name ]] || name="[unknown]"
        else
            name="[no-comm]"
        fi

        printf "%-8s | %s\n" "$pid" "$name"

        [[ -r /proc/$pid/status ]] || break
        ppid=$(awk '/^PPid:/ {print $2; exit}' /proc/$pid/status)
        [[ -n $ppid && $ppid -ne $pid ]] || break

        pid=$ppid
    done
}

disk_compress() {
    local dev="$1"
    local outfile="$2"

    if [[ -z "$dev" || -z "$outfile" ]]; then
        echo "Usage: disk_compress <device> <output.zst>" >&2
        return 1
    fi

    if [[ ! -b "$dev" ]]; then
        echo "Error: '$dev' is not a block device." >&2
        return 1
    fi

    echo "Imaging $dev -> $outfile.."
    sudo dd if="$dev" bs=16M status=none | \
        pv -s $(sudo blockdev --getsize64 "$dev") | \
        zstd -T0 -19 -q -o "$outfile"

    echo "Validating.."
    local md5_zst
    md5_zst=$(zstdcat "$outfile" | md5sum | awk '{print $1}')

    local md5_dev
    md5_dev=$(sudo dd if="$dev" bs=16M status=none | \
        pv -s $(sudo blockdev --getsize64 "$dev") | \
        md5sum | awk '{print $1}')

    if [[ "$md5_zst" != "$md5_dev" ]]; then
        echo "Warning: Checksums do NOT match!"
        echo "MD5 of zst: $md5_zst"
        echo "MD5 of dev: $md5_dev"
    fi

    echo "Done: $outfile"
}

disk_decompress() {
    local infile="$1"
    local dev="$2"

    if [[ -z "$infile" || -z "$dev" ]]; then
        echo "Usage: disk_decompress <input.zst> <device>" >&2
        return 1
    fi

    if [[ ! -b "$dev" ]]; then
        echo "Error: '$dev' is not a block device." >&2
        return 1
    fi

    echo "Restoring $infile -> $dev ..."
    zstd -dc -q "$infile" |\
    sudo dd of="$dev" bs=16M status=progress conv=fsync

    echo "Validating.."
    local md5_zst
    md5_zst=$(zstdcat "$infile" | md5sum | awk '{print $1}')

    local md5_dev
    md5_dev=$(sudo dd if="$dev" bs=16M status=none | \
        pv -s $(sudo blockdev --getsize64 "$dev") | \
        md5sum | awk '{print $1}')

    if [[ "$md5_zst" != "$md5_dev" ]]; then
        echo "Warning: Checksums do NOT match!"
        echo "MD5 of zst: $md5_zst"
        echo "MD5 of dev: $md5_dev"
    fi

    echo "Done writing to $dev"
}

t() {
    command -v tmux >/dev/null 2>&1 || {
        echo "tmux not installed"
        return 1
    }

    echo "tmux:"
    echo "  1) Create session"
    echo "  2) Attach to newest session"
    echo "  3) Attach to named session"
    echo "  4) Detach everyone"
    echo "  5) Kill all sessions"
    echo "  q) Abort"
    echo
    read -rp "Select option [1-5/q]: " opt

    case "$opt" in
        1)
            read -rp "Session name: " name
            [ -z "$name" ] && { echo "No name given"; return 1; }
            tmux new -s "$name"
            ;;
        2)
            tmux ls >/dev/null 2>&1 || {
                echo "No tmux sessions"
                return 1
            }
            # newest = last in list
            session=$(tmux ls -F '#{session_name}' | tail -n 1)
            tmux attach -t "$session"
            ;;
        3)
            tmux ls >/dev/null 2>&1 || {
                echo "No tmux sessions"
                return 1
            }
            echo "Sessions:"
            tmux ls -F '#{session_name}'
            echo
            read -rp "Session name: " name
            [ -z "$name" ] && { echo "No name given"; return 1; }
            tmux attach -t "$name"
            ;;
        4)
            tmux detach-client -a
            ;;
        5)
            read -rp "Really kill ALL tmux sessions? [y/N]: " confirm
            case "$confirm" in
                y|Y)
                    tmux kill-server
                    ;;
                *)
                    echo "Aborted"
                    ;;
            esac
            ;;
        q)
            return 0
            ;;
        *)
            echo "Invalid option"
            return 1
            ;;
    esac
}

# Replace tabs with four spaces
# Usage: detab4 <file>
detab4() {
  if [ "$#" -ne 1 ]; then
    echo "Usage: detab4 <file>"
    return 2
  fi
  local file="$1"
  if [ ! -f "$file" ]; then
    echo "detab4: '$file' not found" >&2
    return 1
  fi
  if [ ! -w "$file" ]; then
    echo "detab4: '$file' not writable" >&2
    return 1
  fi
  # Replace literal tab characters with four spaces in-place
  perl -pi -e 's/\t/    /g' "$file"
}

alias ldrestart="sudo systemctl soft-reboot"
alias lurpak="flatpak"
alias dropdns="sudo resolvectl flush-caches"

# usage: mkjunk <folder> <N>
mkjunk() {
    local dir="$1" n="$2" batch=50 kb
    mkdir -p "$dir"
    for ((i=1; i<=n; i++)); do
        kb=$((RANDOM % 28 + 3))
        dd if=/dev/urandom of="$dir/file_$i.bin" bs=1024 count="$kb" status=none &
        if (( i % batch == 0 )); then
            wait
        fi
    done
    wait
}

hermesfix() {
    local file="${XDG_CONFIG_HOME:-$HOME/.config}/Hermes/windows-sandbox-fallback.json"
    if [[ ! -f "$file" ]]; then
        echo "No fallback marker at $file - nothing to do."
        return 0
    fi
    echo "Current: $(cat "$file")"
    if grep -q '"state": *"ok"' "$file"; then
        echo "Marker already ok."
        return 0
    fi
    if pgrep -af 'hermes-agent-desktop|Hermes' | grep -q electron44; then
        echo "Hermes Desktop appears to be running - quit it first."
        return 1
    fi
    local version
    version="$(hermes-desktop --version 2>/dev/null | sed -n 's/.*(\(v[0-9.]*\)).*/\1/p')"
    if [[ -z "$version" ]]; then
        echo "Could not determine hermes-desktop version."
        return 1
    fi
    printf '%s\n' "{\"state\":\"ok\",\"reason\":\"\",\"version\":\"$version\"}" > "$file"
    echo "Reset to ok. Relaunch hermes-desktop."
}

gguf_convert_venv() (
    local venv=/tmp/gguf-convert-venv
    local requirements=requirements/requirements-convert_hf_to_gguf.txt

    if (( $# != 0 )); then
        printf 'Usage: gguf_convert_venv (recreates %s)\n' "$venv" >&2
        return 2
    fi
    if ! command -v uv >/dev/null 2>&1; then
        printf 'Error: uv not found in PATH\n' >&2
        return 1
    fi
    cd "$HOME/git/llama.cpp" || return
    if [[ ! -r "$requirements" || ! -r convert_hf_to_gguf.py ]]; then
        printf 'Error: llama.cpp converter or requirements not found in %s\n' "$PWD" >&2
        return 1
    fi
    if [[ -L "$venv" || ( -e "$venv" && ! -f "$venv/pyvenv.cfg" ) ]]; then
        printf 'Error: refusing to clear %s (not a venv directory)\n' "$venv" >&2
        return 1
    fi

    uv venv --clear --python 3.14 --no-python-downloads "$venv" || return
    uv pip install --python "$venv/bin/python" -r "$requirements" \
        --extra-index-url https://download.pytorch.org/whl/cpu || return
    # The converter pins Transformers 4.x, but Qwen4's tokenizer needs 5.x.
    uv pip install --python "$venv/bin/python" --upgrade 'transformers==5.26.0' || return
    "$venv/bin/python" -c 'from transformers import TokenizersBackend' || return
    "$venv/bin/python" convert_hf_to_gguf.py --help >/dev/null || return
    printf 'GGUF converter Python: %s/bin/python\n' "$venv"
)

kleidi_quant() {
    if [[ $# -lt 2 ]]; then
        echo "Usage: kleidi_quant <in.gguf> <out.gguf> [extra llama-quantize flags]" >&2
        return 2
    fi
    local in="$1" out="$2"
    shift 2

    local -a flags=()
    local allow=true
    for arg in "$@"; do
        [[ "$arg" == "--no-requant" ]] && { allow=false; continue; }
        flags+=("$arg")
    done

    $allow && flags=(--allow-requantize "${flags[@]}")

    if ! command -v llama-quantize >/dev/null 2>&1; then
        echo "Error: llama-quantize not found in PATH" >&2
        return 1
    fi

    llama-quantize "${flags[@]}" "$in" "$out" Q4_0
}

qwen4_fast_quant() {
    if (( $# < 2 || $# > 3 )); then
        printf 'Usage: qwen4_fast_quant <bf16.gguf> <out.gguf> [q1_0|q2_k|q2_0]\n' >&2
        return 2
    fi

    local expert_type=${3:-q1_0}
    case "$expert_type" in
        q1_0|q2_k|q2_0) ;;
        *) printf 'Unsupported expert type: %s\n' "$expert_type" >&2; return 2 ;;
    esac

    "$HOME/git/llama.cpp/build/bin/llama-quantize" --pure \
        --tensor-type '^per_layer_token_embd\.weight$=q2_0' \
        --tensor-type "^blk\.[0-9]+\.ffn_(gate|up|down)_exps\.weight$=$expert_type" \
        "$1" "$2" Q4_0
}

iq2_quant() {
    if [[ $# -lt 2 ]]; then
        echo "Usage: iq2_quant <in.gguf> <out.gguf> [extra llama-quantize flags]" >&2
        return 2
    fi
    local in="$1" out="$2"
    shift 2

    local -a flags=()
    local allow=true
    for arg in "$@"; do
        [[ "$arg" == "--no-requant" ]] && { allow=false; continue; }
        flags+=("$arg")
    done

    $allow && flags=(--allow-requantize "${flags[@]}")

    if ! command -v llama-quantize >/dev/null 2>&1; then
        echo "Error: llama-quantize not found in PATH" >&2
        return 1
    fi

    llama-quantize "${flags[@]}" "$in" "$out" Q2_K
}

q4_0_quant() {
    if [[ $# -lt 2 ]]; then
        echo "Usage: bland_quant <in.gguf> <out.gguf> [extra llama-quantize flags]" >&2
        return 2
    fi
    local in="$1" out="$2"
    shift 2

    local -a flags=()
    local allow=true
    for arg in "$@"; do
        [[ "$arg" == "--no-requant" ]] && { allow=false; continue; }
        flags+=("$arg")
    done

    $allow && flags=(--allow-requantize "${flags[@]}")

    if ! command -v llama-quantize >/dev/null 2>&1; then
        echo "Error: llama-quantize not found in PATH" >&2
        return 1
    fi

    llama-quantize "${flags[@]}" "$in" "$out" Q4_0
}

q4_k_s_quant() {
    if [[ $# -lt 2 ]]; then
        echo "Usage: q4_k_s_quant <in.gguf> <out.gguf> [extra llama-quantize flags]" >&2
        return 2
    fi
    local in="$1" out="$2"
    shift 2

    local -a flags=()
    local allow=true
    for arg in "$@"; do
        [[ "$arg" == "--no-requant" ]] && { allow=false; continue; }
        flags+=("$arg")
    done

    $allow && flags=(--allow-requantize "${flags[@]}")

    if ! command -v llama-quantize >/dev/null 2>&1; then
        echo "Error: llama-quantize not found in PATH" >&2
        return 1
    fi

    llama-quantize "${flags[@]}" "$in" "$out" Q4_K_S
}

q3_k_m_quant() {
    if [[ $# -lt 2 ]]; then
        echo "Usage: q3_k_m_quant <in.gguf> <out.gguf> [extra llama-quantize flags]" >&2
        return 2
    fi
    local in="$1" out="$2"
    shift 2

    local -a flags=()
    local allow=true
    for arg in "$@"; do
        [[ "$arg" == "--no-requant" ]] && { allow=false; continue; }
        flags+=("$arg")
    done

    $allow && flags=(--allow-requantize "${flags[@]}")

    if ! command -v llama-quantize >/dev/null 2>&1; then
        echo "Error: llama-quantize not found in PATH" >&2
        return 1
    fi

    llama-quantize "${flags[@]}" "$in" "$out" Q3_K_M
}

alias helium-debug="helium-browser --remote-debugging-port=9222 --user-data-dir=/tmp/chrome-debug"

dns_clear() {
    sudo resolvectl flush-caches
    sudo ip -4 neigh flush all
    sudo ip -6 neigh flush all
}

alias btrfs-clear="sudo btrfs device stats --reset"
