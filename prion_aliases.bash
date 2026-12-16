alias raids="sudo btrfs filesystem usage /mnt/Array && echo && sudo btrfs device stats /mnt/Array"
alias rcon='mcrcon -P 25575 -p "$MCRCON"'
alias nv="sudo nvtop"

gpuperf() {
    local dev gpu= policy
    for dev in /sys/class/drm/card[0-9]*/device; do
        [[ $dev =~ /card[0-9]+/device$ ]] || continue
        [[ -r $dev/vendor && $(<"$dev/vendor") == 0x1002 ]] || continue
        [[ -e $dev/power_dpm_force_performance_level ]] || continue
        if [[ -n $gpu ]]; then
            echo 'Multiple AMD GPUs found; refusing to guess.' >&2
            return 1
        fi
        gpu=$dev
    done
    if [[ -z $gpu ]]; then
        echo 'No AMD GPU with DPM controls found.' >&2
        return 1
    fi

    policy=$gpu/power_dpm_force_performance_level
    case ${1:-status} in
        high|auto|low) printf '%s\n' "$1" | sudo tee "$policy" ;;
        status)
            printf 'Policy: '
            cat "$policy"
            echo 'Core clocks:'
            cat "$gpu/pp_dpm_sclk"
            echo 'Memory clocks:'
            cat "$gpu/pp_dpm_mclk"
            ;;
        *) echo 'Usage: gpuperf [high|auto|low|status]' >&2; return 2 ;;
    esac
}

alias gpuhigh='gpuperf high'
alias gpuauto='gpuperf auto'
alias gpulow='gpuperf low'
alias gpustat='gpuperf status'

nollm() {
    systemctl --user stop llama.gemma
    systemctl --user stop llama.gemma.low
    systemctl --user stop llama.biggemma
    systemctl --user stop llama.qwen
    systemctl --user stop llama.qwen.low

    sudo killall -s9 llama-server 2>/dev/null || true
}

killllm() {
    systemctl --user kill llama.gemma
    systemctl --user kill llama.gemma.low
    systemctl --user kill llama.biggemma

    sudo killall -s9 llama-server 2>/dev/null || true
}

gemma() {
    nollm
    systemctl --user start llama.gemma
}

lowgemma() {
    nollm
    systemctl --user start llama.gemma.low
}

biggemma() {
    nollm
    systemctl --user start llama.biggemma
}

qwen() {
    nollm
    systemctl --user start llama.qwen
}

lowqwen() {
    nollm
    systemctl --user start llama.qwen.low
}

bake() {
    cd /home/bill88t/git/Beryllium

    local dir="/mnt/Array/BUILD"
    echo "Cleaning $dir"
    [ -d "$dir" ] && sudo rm -rf "$dir"

    mkdir "$dir"
    sudo mkimage/mkimage.py -w $dir -o /mnt/Array/Images -c ./images/"$1"/ -x

    local status=$?
    [ $status -ne 0 ] && sudo rm -rf "$dir"

    cd -
    return $status
}

bake_iso() {
    cd /home/bill88t/git/Beryllium/iso

    local dir="/mnt/Array/BUILD"
    echo "Cleaning $dir"
    [ -d "$dir" ] && sudo rm -rf "$dir"

    mkdir "$dir"
    sudo ./mkarchiso -v -w $dir -o /mnt/Array/Images ./"$1"

    local status=$?
    [ $status -ne 0 ] && sudo rm -rf "$dir"

    cd -
    return $status
}

export PATH="$HOME/git/llama.cpp/build/bin:$PATH"

build_llama() {
    cd /home/bill88t/git/llama.cpp

    if [ -d build ]; then
        echo "Removing existing build dir"
        rm -rf build
    fi

    cmake -B build -DCMAKE_BUILD_TYPE=Release -DGGML_CCACHE=OFF -DGGML_NATIVE=ON -DGGML_VULKAN=ON -DGGML_CPU_KLEIDIAI=ON
    cmake --build build --config Release -j15
}

update_llama() {
    cd /home/bill88t/git/llama.cpp
    git pull
    build_llama
}
