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
