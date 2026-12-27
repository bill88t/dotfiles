HISTCONTROL=ignoreboth
shopt -s histappend
HISTSIZE=50000
HISTFILESIZE=50000
HISTTIMEFORMAT='%F %T  '
shopt -s checkwinsize

git_branch() {
    local branch
    if branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null); then
        echo "$branch"
    fi
}

_build_ps1() {
    local sections=()

    if [[ -n $PORTABLE_ENV ]]; then
        sections+=("\[\e[33m\]$PORTABLE_ENV\[\e[0m\]")
    fi

    local user='\u'
    local host='\h'
    if [[ -n $TERMUX_VERSION ]]; then
        user='bill88t'
        host="$HOSTNAME"
    fi
    sections+=("\[\e[38;5;37m\]$user\[\e[0m\]@\[\e[38;5;37m\]$host\[\e[0m\]")

    sections+=("| \[\e[33m\]\w\[\e[0m\]")

    local gb=$(git_branch)
    if [[ -n $gb ]]; then
        sections+=("| \[\e[92m\]$gb\[\e[0m\]")
    fi

    local prompt_body
    prompt_body="$(echo "${sections[*]}")"

    PS1="\[\e[0m\][$prompt_body]\[\e[1;38;5;37m\]>\[\e[0m\] "

    # Window title: "Remote: " prefix on ssh sessions, "Local: " otherwise
    local title_prefix="Local: "
    if [[ -n $SSH_CONNECTION ]]; then
        title_prefix="Remote: "
    fi
    local title_dir=${PWD//$HOME/\~}
    printf '\e]0;%s%s@%s:%s\e\\' "$title_prefix" "$USER" "$HOSTNAME" "$title_dir"
}

# unset first: /etc/bash.bashrc appends its own title printf via PROMPT_COMMAND+=(),
# and on bash >= 5.1 PROMPT_COMMAND is an array — a plain assignment would leave
# that element running after _build_ps1 and stomp our title.
unset PROMPT_COMMAND
PROMPT_COMMAND=('history -a' _build_ps1)

export LS_COLORS='rs=0:di=01;34:ln=01;36:mh=00:pi=40;33:so=01;35:do=01;35:bd=40;33;01:cd=40;33;01:or=40;31;01:mi=00:su=37;41:sg=30;43:ca=00:tw=30;42:ow=34;42:st=37;44:ex=01;32:*.7z=01;31:*.ace=01;31:*.alz=01;31:*.apk=01;31:*.arc=01;31:*.arj=01;31:*.bz=01;31:*.bz2=01;31:*.cab=01;31:*.cpio=01;31:*.crate=01;31:*.deb=01;31:*.drpm=01;31:*.dwm=01;31:*.dz=01;31:*.ear=01;31:*.egg=01;31:*.esd=01;31:*.gz=01;31:*.jar=01;31:*.lha=01;31:*.lrz=01;31:*.lz=01;31:*.lz4=01;31:*.lzh=01;31:*.lzma=01;31:*.lzo=01;31:*.pyz=01;31:*.rar=01;31:*.rpm=01;31:*.rz=01;31:*.sar=01;31:*.swm=01;31:*.t7z=01;31:*.tar=01;31:*.taz=01;31:*.tbz=01;31:*.tbz2=01;31:*.tgz=01;31:*.tlz=01;31:*.txz=01;31:*.tz=01;31:*.tzo=01;31:*.tzst=01;31:*.udeb=01;31:*.war=01;31:*.whl=01;31:*.wim=01;31:*.xz=01;31:*.z=01;31:*.zip=01;31:*.zoo=01;31:*.zst=01;31:*.avif=01;35:*.jpg=01;35:*.jpeg=01;35:*.jxl=01;35:*.mjpg=01;35:*.mjpeg=01;35:*.gif=01;35:*.bmp=01;35:*.pbm=01;35:*.pgm=01;35:*.ppm=01;35:*.tga=01;35:*.xbm=01;35:*.xpm=01;35:*.tif=01;35:*.tiff=01;35:*.png=01;35:*.svg=01;35:*.svgz=01;35:*.mng=01;35:*.pcx=01;35:*.mov=01;35:*.mpg=01;35:*.mpeg=01;35:*.m2v=01;35:*.mkv=01;35:*.webm=01;35:*.webp=01;35:*.ogm=01;35:*.mp4=01;35:*.m4v=01;35:*.mp4v=01;35:*.vob=01;35:*.qt=01;35:*.nuv=01;35:*.wmv=01;35:*.asf=01;35:*.rm=01;35:*.rmvb=01;35:*.flc=01;35:*.avi=01;35:*.fli=01;35:*.flv=01;35:*.gl=01;35:*.dl=01;35:*.xcf=01;35:*.xwd=01;35:*.yuv=01;35:*.cgm=01;35:*.emf=01;35:*.ogv=01;35:*.ogx=01;35:*.aac=00;36:*.au=00;36:*.flac=00;36:*.m4a=00;36:*.mid=00;36:*.midi=00;36:*.mka=00;36:*.mp3=00;36:*.mpc=00;36:*.ogg=00;36:*.ra=00;36:*.wav=00;36:*.oga=00;36:*.opus=00;36:*.spx=00;36:*.xspf=00;36:*~=00;90:*#=00;90:*.bak=00;90:*.crdownload=00;90:*.dpkg-dist=00;90:*.dpkg-new=00;90:*.dpkg-old=00;90:*.dpkg-tmp=00;90:*.old=00;90:*.orig=00;90:*.part=00;90:*.rej=00;90:*.rpmnew=00;90:*.rpmorig=00;90:*.rpmsave=00;90:*.swp=00;90:*.tmp=00;90:*.ucf-dist=00;90:*.ucf-new=00;90:*.ucf-old=00;90:';

alias ls='ls --color=auto'

alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'

if ! shopt -oq posix; then
    if [ -f /usr/share/bash-completion/bash_completion ]; then
        . /usr/share/bash-completion/bash_completion
    elif [ -f /etc/bash_completion ]; then
        . /etc/bash_completion
    fi
fi

export GPG_TTY=$(tty)

export GCC_COLORS="error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01"
export PATH="$HOME/git/dotfiles:$HOME/.local/bin:$PATH"

export EDITOR="$HOME/git/dotfiles/.editor"

export CCACHE_MAXSIZE="10G"

e() {
    $HOME/git/dotfiles/.editor "$@"
}

# Add Go bin dir to PATH if Go is installed
if command -v go >/dev/null 2>&1; then
    GOBIN_PATH="$(go env GOPATH)/bin"
    case ":$PATH:" in
        *":$GOBIN_PATH:"*) ;;
        *) export PATH="$PATH:$GOBIN_PATH" ;;
    esac
fi

# Auto-select best available pager for systemd and general use
if command -v most >/dev/null 2>&1; then
    export PAGER=most
elif command -v less >/dev/null 2>&1; then
    export PAGER=less
elif command -v more >/dev/null 2>&1; then
    export PAGER=more
else
    export PAGER=cat
fi

export SYSTEMD_PAGER="$PAGER"

if [[ -f "$HOME/Documents/lockbox.gpb" ]]; then
    export GPMASTER_LOCKBOX_PATH="$HOME/Documents/lockbox.gpb"
elif [[ -f "$HOME/storage/shared/Documents/lockbox.gpb" ]]; then
    export GPMASTER_LOCKBOX_PATH="$HOME/storage/shared/Documents/lockbox.gpb"
fi

export SECRETS_LOADED=0
