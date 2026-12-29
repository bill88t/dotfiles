charge() {
    if [[ $# != 1 || ! $1 =~ ^(0|[1-9][0-9]?|100)$ ]]; then
        echo 'Usage: charge <0-100>' >&2
        return 2
    fi
    printf '%s\n' "$1" | sudo tee /sys/class/power_supply/sc8886-input/charge_control_end_threshold >/dev/null
}

bake() {
    cd /home/bill88t/git/Beryllium

    local dir="/mnt/Beeg/BUILD"
    echo "Cleaning $dir"
    [ -d "$dir" ] && sudo rm -rf "$dir"

    mkdir "$dir"
    sudo mkimage/mkimage.py -w $dir -o /mnt/Beeg/Images -c ./images/"$1"/ -x

    local status=$?
    [ $status -ne 0 ] && sudo rm -rf "$dir"

    cd -
    return $status
}

bake_iso() {
    cd /home/bill88t/git/Beryllium/iso

    local dir="/mnt/Beeg/BUILD"
    echo "Cleaning $dir"
    [ -d "$dir" ] && sudo rm -rf "$dir"

    mkdir "$dir"
    sudo ./mkarchiso -v -w $dir -o /mnt/Beeg/Images ./"$1"

    local status=$?
    [ $status -ne 0 ] && sudo rm -rf "$dir"

    cd -
    return $status
}

alias mars="_JAVA_AWT_WM_NONREPARENTING=1 java -Dsun.java2d.uiScale=2.0 -jar /mnt/Beeg/Mars4_5.jar"

export PATH="$HOME/git/llama.cpp/build/bin:$PATH"

build_llama() {
    local work="$HOME/git"
    local llama_build="$work/llama.cpp/build"
    local rocket_build="$work/ggml-rocket/build-dl"

    cd "$work/llama.cpp" || return $?

    if [[ -d "$llama_build" ]]; then
        echo "Removing existing llama.cpp build dir: $llama_build"
        srm -rf "$llama_build" || return $?
    fi

    if [[ -d "$rocket_build" ]]; then
        echo "Removing existing ggml-rocket build dir: $rocket_build"
        srm -rf "$rocket_build" || return $?
    fi

    cmake -S "$work/llama.cpp" -B "$llama_build" \
        -DCMAKE_BUILD_TYPE=Release \
        -DGGML_NATIVE=ON \
        -DGGML_CPU_KLEIDIAI=ON \
        -DGGML_BACKEND_DL=ON \
        -DBUILD_SHARED_LIBS=ON || return $?

    cmake --build "$llama_build" --config Release -j8 || return $?

    cmake -S "$work/ggml-rocket" -B "$rocket_build" \
        -DGGML_ROCKET_DL=ON \
        -DHOST_DIR="$work/llama.cpp" \
        -DGGML_LIB_DIR="$llama_build/bin" \
        -DROCKETNPU_DIR="$work/rocket-userspace" || return $?

    cmake --build "$rocket_build" --parallel 8
}

update_llama() {
    cd /home/bill88t/git/llama.cpp
    git pull
    build_llama
}
