alias yayau='while pacman -Qdtq >/dev/null 2>&1; do sudo pacman -Rns $(pacman -Qdtq); done' # Autoremove
alias yayauf='while pacman -Qdtq >/dev/null 2>&1; do sudo pacman -Rns --noconfirm $(pacman -Qdtq); done'

alias yaycc='
echo "==> Removing orphaned packages..."
orphans=$(pacman -Qdtq 2>/dev/null)
if [[ -n "$orphans" ]]; then
  sudo pacman -Rns --noconfirm $orphans
else
  echo "   No orphans found."
fi

echo "==> Cleaning pacman cache..."
sudo rm -rf /var/cache/pacman/pkg/download-* 2>/dev/null || true

if [[ -d ~/Built ]]; then
  echo "==> Cleaning ~/Built..."
  rm -rf ~/Built/* 2>/dev/null || true
fi

echo "==> Deep cleaning yay cache..."
yes | yay -Scc >/dev/null 1>/dev/null 2>/dev/null
'

alias yayc='
echo "==> Removing orphaned packages..."
orphans=$(pacman -Qdtq 2>/dev/null)
if [[ -n "$orphans" ]]; then
  sudo pacman -Rns $orphans
else
  echo "   No orphans found."
fi

if compgen -G "/var/cache/pacman/pkg/download-*" >/dev/null; then
  if read -r -p "Remove /var/cache/pacman/pkg/download-*? [y/N] " reply && [[ $reply =~ ^[Yy]([Ee][Ss])?$ ]]; then
    sudo rm -rf /var/cache/pacman/pkg/download-*
  fi
fi

echo "==> Deep cleaning yay cache..."
yes | yay -Scc
'

alias yayd='yay -Su --devel' # Devel packages upgrade
alias yayexpl="yay -Qeq"

alias mksrc="(updpkgsums || true) && (makepkg --printsrcinfo > .SRCINFO || true)"
alias mkncs="makepkg -rA --skipchecksums --skippgpcheck -s"
alias mkncsi="makepkg -rA --skipchecksums --skippgpcheck -si"
alias mkncsif="makepkg -rA --skipchecksums --skippgpcheck -si --noconfirm"
alias mks="(updpkgsums || true) && makepkg -sr"
alias mksi="(updpkgsums || true) && makepkg -si"
alias mksif="(updpkgsums || true) && makepkg -si --noconfirm"
alias mkndcs="makepkg -dA --skipchecksums --skippgpcheck -s"
alias mkndcsi="makepkg -dA --skipchecksums --skippgpcheck -si"
alias mkndcsif="makepkg -dA --skipchecksums --skippgpcheck -si --noconfirm"
alias mkr="(updpkgsums || true) && rm -rf src *.zst && makepkg -sr"
alias mkri="(updpkgsums || true) && rm -rf src *.zst && makepkg -si"
alias mkrif="(updpkgsums || true) && rm -rf src *.zst && makepkg -si --noconfirm"
alias mkndcr="rm -rf src *.zst && makepkg -dA --skipchecksums --skippgpcheck -s"
alias mkndcri="rm -rf src *.zst && makepkg -dA --skipchecksums --skippgpcheck -si"
alias mkndcrif="rm -rf src *.zst && makepkg -dA --skipchecksums --skippgpcheck -si --noconfirm"
alias mksd="(updpkgsums || true) && makepkg -sd"
alias mksdi="(updpkgsums || true) && makepkg -sid"
alias mksdif="(updpkgsums || true) && makepkg -sid --noconfirm"
alias mkdl="(updpkgsums || true) && makepkg --nobuild"
alias mkc="rm -rf pkg src"
alias mkcc="([ -d ~/Built ] && rm ~/Built/* 2>/dev/null || true) && rm -rf pkg src *.zst"
alias mkrpk="makepkg -Rdf"
alias mkms="makepkg --noprepare --noextract -df"

yaydown() {
    for pkg in "$@"; do
        file=$(basename "$(pacman -Sp "$pkg" --cachedir="$(pwd)" --noconfirm 2>/dev/null)")
        sudo pacman -Sw --cachedir="$(pwd)" --noconfirm "$pkg"
        sudo chown "$(id -u):$(id -g)" "$file"
        sudo rm "$file".sig
    done
}

_upkg_refresh_db() {
    local repo_dir="$1" dbbase="$2"
    rm -f -- "$repo_dir/$dbbase.db" "$repo_dir/$dbbase.files" || return 1
    cp -- "$repo_dir/$dbbase.db.tar.gz" "$repo_dir/$dbbase.db" || return 1
    cp -- "$repo_dir/$dbbase.files.tar.gz" "$repo_dir/$dbbase.files"
}

_upkg_restore_snapshot() {
    local backup="$1" repo_dir="$2" dbarchive="$3" dbbase="$4"
    rm -f -- "$repo_dir/$dbarchive" "$repo_dir/$dbbase.files.tar.gz" "$repo_dir/$dbbase.db" "$repo_dir/$dbbase.files" "$repo_dir/$dbarchive.old" "$repo_dir/$dbbase.files.tar.gz.old" || return 1
    cp -a -- "$backup"/. "$repo_dir/"
}

_upkg_abort_transaction() {
    local backup="$1" repo_dir="$2" dbarchive="$3" dbbase="$4"
    local stage="$5" fname="$6" payload="$7" status="$8"
    trap - INT TERM HUP
    if [[ ! -e "$payload/$fname" ]]; then
        if ! rm -f -- "$repo_dir/$fname" "$repo_dir/$fname.sig"; then
            printf 'Rollback incomplete; could not remove new package files. Recovery data retained at %s\n' "$stage" >&2
            exit "$status"
        fi
    fi
    if ! _upkg_restore_snapshot "$backup" "$repo_dir" "$dbarchive" "$dbbase"; then
        printf 'Interrupted promotion; rollback failed. Recovery data retained at %s\n' "$stage" >&2
        exit "$status"
    fi
    rm -rf -- "$stage"
    printf 'Promotion interrupted; repository state restored.\n' >&2
    exit "$status"
}

upkg() {
    local target="stable"
    if [[ "${1:-}" == "--testing" || "${1:-}" == "--experimental" ]]; then
        target="${1#--}"
        shift
    fi
    local pkg
    if (( $# == 0 )); then
        printf 'Usage: upkg [--testing|--experimental] exact-package-name [exact-package-name ...]\n' >&2
        return 2
    fi
    for pkg in "$@"; do
        if [[ -z "$pkg" || "$pkg" == -* || "$pkg" == */* || "$pkg" == *$'\n'* ]]; then
            printf 'Expected an exact package name, got: %q\n' "$pkg" >&2
            return 2
        fi
    done
    for pkg in "$@"; do
        _upkg_promote_one "$target" "$pkg" || return $?
    done
}

_upkg_promote_one() {
    local target="$1" pkg="$2"
    local built_dir="$HOME/Built"
    local repo_root=""
    local candidate metadata candidate_name candidate_arch staged_name staged_arch
    local newpkg="" arch="" repo_dir dbbase dbarchive fname
    local lock_fd lock_dir listing db_sig_candidate
    local -a candidates=() oldpkgs=()
    local stage backup payload oldpkg oldsig
    local source_stamp current_stamp source_stat_format='%d:%i:%s:%y:%z'

    for candidate in "$HOME/Repo" "/mnt/data/Repo" "/mnt/Array/Repo" "/mnt/Beeg/Repo"; do
        if [[ -d "$candidate/repo" ]]; then
            repo_root="$candidate/repo"
            break
        fi
    done
    if [[ -z "$repo_root" ]]; then
        printf 'Could not find repository at ~/Repo, /mnt/data/Repo, or /mnt/Array/Repo.\n' >&2
        return 1
    fi
    if [[ ! -d "$built_dir" ]]; then
        printf 'Build output directory does not exist: %s\n' "$built_dir" >&2
        return 1
    fi
    if ! command -v bsdtar >/dev/null 2>&1 || ! command -v repo-add >/dev/null 2>&1 ||
       ! command -v repo-remove >/dev/null 2>&1 || ! command -v gpg >/dev/null 2>&1 ||
       ! command -v flock >/dev/null 2>&1; then
        printf 'Required package/database/signature/locking tool is missing.\n' >&2
        return 1
    fi
    if ! declare -F gpsign >/dev/null; then
        printf 'gpsign is not defined; source the dotfiles GPG aliases first.\n' >&2
        return 1
    fi

    listing=$(mktemp "${TMPDIR:-/tmp}/upkg-list.XXXXXX") || return 1
    if ! find "$built_dir" -mindepth 1 -maxdepth 1 -type f -name '*.pkg.tar.zst' -print0 > "$listing"; then
        printf 'Could not enumerate packages in %s\n' "$built_dir" >&2
        rm -f -- "$listing"
        return 1
    fi
    mapfile -d '' -t candidates < "$listing" || { rm -f -- "$listing"; return 1; }
    rm -f -- "$listing" || return 1
    for candidate in "${candidates[@]}"; do
        # Strip -pkgver-pkgrel-arch.pkg.tar.zst; .PKGINFO still decides the match.
        candidate_name=${candidate##*/}
        [[ ${candidate_name%-*-*-*} == "$pkg" ]] || continue
        if ! metadata=$(bsdtar -xOf "$candidate" .PKGINFO 2>/dev/null); then
            printf 'Cannot read package metadata: %s\n' "$candidate" >&2
            return 1
        fi
        candidate_name=$(awk -F ' = ' '$1 == "pkgname" { count++; value=$2 } END { if (count == 1) print value }' <<< "$metadata")
        candidate_arch=$(awk -F ' = ' '$1 == "arch" { count++; value=$2 } END { if (count == 1) print value }' <<< "$metadata")
        if [[ -z "$candidate_name" || -z "$candidate_arch" ]]; then
            printf 'Package metadata must contain exactly one pkgname and arch: %s\n' "$candidate" >&2
            return 1
        fi
        if [[ "$candidate_name" == "$pkg" ]]; then
            if [[ -n "$newpkg" ]]; then
                printf 'Ambiguous: multiple exact package matches for %q in %s:\n  %s\n  %s\n' \
                    "$pkg" "$built_dir" "$newpkg" "$candidate" >&2
                return 1
            fi
            newpkg="$candidate"
            arch="$candidate_arch"
        fi
    done

    if [[ -z "$newpkg" ]]; then
        printf 'No exact package-name match for %q in %s\n' "$pkg" "$built_dir" >&2
        return 1
    fi
    case "$arch" in
        aarch64|x86_64|riscv64)
            if [[ "$target" == testing || "$target" == experimental ]]; then
                dbbase="Beryllium-$target"
                repo_dir="$repo_root/$dbbase/$arch"
            else
                repo_dir="$repo_root/Beryllium/$arch"
                dbbase="Beryllium"
            fi
            ;;
        any)
            if [[ "$target" == testing || "$target" == experimental ]]; then
                printf 'The %s repository has no any-architecture target.\n' "$target" >&2
                return 1
            fi
            repo_dir="$repo_root/Beryllium-any/any"
            dbbase="Beryllium-any"
            ;;
        *)
            printf 'Unsupported package architecture %q for %s\n' "$arch" "$newpkg" >&2
            return 1
            ;;
    esac
    if [[ ! -d "$repo_dir" ]]; then
        printf 'Repository directory is missing: %s\n' "$repo_dir" >&2
        return 1
    fi
    (
        lock_dir="$HOME/.cache/upkg-locks"
        if ! mkdir -p -- "$lock_dir" || ! exec {lock_fd}>"$lock_dir/${target}-${arch}.lock"; then
            printf 'Could not open the promotion lock under %s\n' "$lock_dir" >&2
            return 1
        fi
        if ! flock -n "$lock_fd"; then
            printf 'Another %s promotion for %s is already running.\n' "$target" "$arch" >&2
            return 1
        fi
        for candidate in "$repo_dir"/.upkg-stage.*; do
            if [[ -e "$candidate" || -L "$candidate" ]]; then
                printf 'Found leftover transaction data at %s; inspect/recover it before another promotion.\n' "$candidate" >&2
                return 1
            fi
        done

        dbarchive="$dbbase.db.tar.gz"
    for candidate in "$dbarchive" "$dbbase.files.tar.gz" "$dbbase.db" "$dbbase.files"; do
        if [[ ! -f "$repo_dir/$candidate" ]]; then
            printf 'Required repository database file is missing: %s/%s\n' "$repo_dir" "$candidate" >&2
            return 1
        fi
    done
    for db_sig_candidate in \
        "$dbarchive.sig" "$dbarchive.old.sig" "$dbarchive.sig.old" \
        "$dbbase.db.sig" "$dbbase.db.sig.old" \
        "$dbbase.files.tar.gz.sig" "$dbbase.files.tar.gz.old.sig" "$dbbase.files.tar.gz.sig.old" \
        "$dbbase.files.sig" "$dbbase.files.sig.old"; do
        if [[ -e "$repo_dir/$db_sig_candidate" || -L "$repo_dir/$db_sig_candidate" ]]; then
            printf 'Database signature exists; refusing to leave it stale: %s/%s\n' \
                "$repo_dir" "$db_sig_candidate" >&2
            return 1
        fi
    done

    fname=$(basename "$newpkg")
    listing=$(mktemp "${TMPDIR:-/tmp}/upkg-list.XXXXXX") || return 1
    if ! find "$repo_dir" -mindepth 1 -maxdepth 1 -type f -name '*.pkg.tar.zst' -print0 > "$listing"; then
        printf 'Could not enumerate packages in %s\n' "$repo_dir" >&2
        rm -f -- "$listing"
        return 1
    fi
    mapfile -d '' -t candidates < "$listing" || { rm -f -- "$listing"; return 1; }
    rm -f -- "$listing" || return 1
    for candidate in "${candidates[@]}"; do
        # Strip -pkgver-pkgrel-arch.pkg.tar.zst; .PKGINFO still decides the match.
        candidate_name=${candidate##*/}
        [[ ${candidate_name%-*-*-*} == "$pkg" ]] || continue
        if ! metadata=$(bsdtar -xOf "$candidate" .PKGINFO 2>/dev/null); then
            printf 'Cannot read repository package metadata: %s\n' "$candidate" >&2
            return 1
        fi
        candidate_name=$(awk -F ' = ' '$1 == "pkgname" { count++; value=$2 } END { if (count == 1) print value }' <<< "$metadata")
        candidate_arch=$(awk -F ' = ' '$1 == "arch" { count++; value=$2 } END { if (count == 1) print value }' <<< "$metadata")
        if [[ -z "$candidate_name" || -z "$candidate_arch" ]]; then
            printf 'Package metadata must contain exactly one pkgname and arch: %s\n' "$candidate" >&2
            return 1
        fi
        if [[ "$candidate_name" == "$pkg" ]]; then
            if [[ "$candidate_arch" != "$arch" ]]; then
                printf 'Existing package %s has architecture %q, expected %q; refusing to replace.\n' \
                    "$candidate" "$candidate_arch" "$arch" >&2
                return 1
            fi
            oldpkgs+=("$candidate")
        fi
    done
    if [[ -e "$repo_dir/$fname" || -L "$repo_dir/$fname" || -e "$repo_dir/$fname.sig" || -L "$repo_dir/$fname.sig" ]]; then
        local collision_is_old=0
        for oldpkg in "${oldpkgs[@]}"; do
            [[ "$oldpkg" == "$repo_dir/$fname" ]] && collision_is_old=1
        done
        if (( ! collision_is_old )); then
            printf 'Refusing to overwrite unrelated repository file: %s/%s\n' "$repo_dir" "$fname" >&2
            return 1
        fi
    fi

    if [[ ! -f "$newpkg" || -L "$newpkg" ]] ||
       ! source_stamp=$(stat -c "$source_stat_format" -- "$newpkg"); then
        printf 'Build artifact is no longer a readable regular file: %s\n' "$newpkg" >&2
        return 1
    fi

    stage=$(mktemp -d "$repo_dir/.upkg-stage.XXXXXX") || return 1
    backup="$stage/backup"
    payload="$stage/payload"
    mkdir -p "$backup" "$payload" || { rm -rf -- "$stage"; return 1; }
    if ! cp -- "$newpkg" "$payload/$fname"; then
        printf 'Could not stage %s; repository left unchanged.\n' "$newpkg" >&2
        rm -rf -- "$stage"
        return 1
    fi
    if ! metadata=$(bsdtar -xOf "$payload/$fname" .PKGINFO 2>/dev/null); then
        printf 'Staged package metadata is unreadable: %s\n' "$fname" >&2
        rm -rf -- "$stage"
        return 1
    fi
    staged_name=$(awk -F ' = ' '$1 == "pkgname" { count++; value=$2 } END { if (count == 1) print value }' <<< "$metadata")
    staged_arch=$(awk -F ' = ' '$1 == "arch" { count++; value=$2 } END { if (count == 1) print value }' <<< "$metadata")
    if [[ "$staged_name" != "$pkg" || "$staged_arch" != "$arch" ]]; then
        printf 'Staged package metadata changed or does not match the requested package/architecture; repository left unchanged.\n' >&2
        rm -rf -- "$stage"
        return 1
    fi
    if ! (builtin cd -- "$payload" && gpsign "$fname"); then
        printf 'Could not sign staged package %s; repository left unchanged.\n' "$fname" >&2
        rm -rf -- "$stage"
        return 1
    fi
    if [[ ! -s "$payload/$fname.sig" ]] || ! gpg --verify "$payload/$fname.sig" "$payload/$fname" >/dev/null 2>&1; then
        printf 'Staged signature is missing or invalid for %s; repository left unchanged.\n' "$fname" >&2
        rm -rf -- "$stage"
        return 1
    fi

    # Keep a recoverable copy of the database and package files until the
    # new package has been added successfully.
    for candidate in "$dbarchive" "$dbbase.files.tar.gz" "$dbbase.db" "$dbbase.files" \
                     "$dbarchive.old" "$dbbase.files.tar.gz.old"; do
        if [[ -e "$repo_dir/$candidate" || -L "$repo_dir/$candidate" ]]; then
            cp -a -- "$repo_dir/$candidate" "$backup/" || { rm -rf -- "$stage"; return 1; }
        fi
    done

    trap '_upkg_abort_transaction "$backup" "$repo_dir" "$dbarchive" "$dbbase" "$stage" "$fname" "$payload" 130' INT
    trap '_upkg_abort_transaction "$backup" "$repo_dir" "$dbarchive" "$dbbase" "$stage" "$fname" "$payload" 143' TERM
    trap '_upkg_abort_transaction "$backup" "$repo_dir" "$dbarchive" "$dbbase" "$stage" "$fname" "$payload" 129' HUP

    if ((${#oldpkgs[@]})); then
        if ! (builtin cd -- "$repo_dir" && repo-remove "$dbarchive" "$pkg"); then
            printf 'Database removal failed for %s; restoring the saved database.\n' "$pkg" >&2
            if ! _upkg_restore_snapshot "$backup" "$repo_dir" "$dbarchive" "$dbbase" 2>/dev/null; then
                printf 'Rollback incomplete; recovery data retained at %s\n' "$stage" >&2
                return 1
            fi
            rm -rf -- "$stage"
            return 1
        fi
        if ! _upkg_refresh_db "$repo_dir" "$dbbase"; then
            printf 'Database refresh failed after removal; restoring the saved repository state.\n' >&2
            if ! _upkg_restore_snapshot "$backup" "$repo_dir" "$dbarchive" "$dbbase" 2>/dev/null; then
                printf 'Rollback incomplete; recovery data retained at %s\n' "$stage" >&2
                return 1
            fi
            rm -rf -- "$stage"
            return 1
        fi
        for oldpkg in "${oldpkgs[@]}"; do
            oldsig="$oldpkg.sig"
            for candidate in "$oldpkg" "$oldsig"; do
                if [[ -e "$candidate" || -L "$candidate" ]]; then
                    if ! mv -- "$candidate" "$backup/"; then
                        printf 'Could not archive old package file %s; attempting rollback.\n' "$candidate" >&2
                        if ! _upkg_restore_snapshot "$backup" "$repo_dir" "$dbarchive" "$dbbase" 2>/dev/null; then
                            printf 'Rollback incomplete; recovery data retained at %s\n' "$stage" >&2
                            return 1
                        fi
                        rm -rf -- "$stage"
                        return 1
                    fi
                fi
            done
        done
    fi

    if ! mv -- "$payload/$fname" "$repo_dir/$fname" || ! mv -- "$payload/$fname.sig" "$repo_dir/$fname.sig"; then
        printf 'Could not install staged package; attempting rollback.\n' >&2
        if ! rm -f -- "$repo_dir/$fname" "$repo_dir/$fname.sig"; then
            printf 'Rollback incomplete; could not remove new package files. Recovery data retained at %s\n' "$stage" >&2
            return 1
        fi
        if ! _upkg_restore_snapshot "$backup" "$repo_dir" "$dbarchive" "$dbbase" 2>/dev/null; then
            printf 'Rollback incomplete; recovery data retained at %s\n' "$stage" >&2
            return 1
        fi
        rm -rf -- "$stage"
        return 1
    fi

    if ! (builtin cd -- "$repo_dir" && repo-add "$dbarchive" "$fname"); then
        printf 'Database add failed for %s; restoring the saved repository state.\n' "$fname" >&2
        if ! rm -f -- "$repo_dir/$fname" "$repo_dir/$fname.sig"; then
            printf 'Rollback incomplete; could not remove new package files. Recovery data retained at %s\n' "$stage" >&2
            return 1
        fi
        if ! _upkg_restore_snapshot "$backup" "$repo_dir" "$dbarchive" "$dbbase" 2>/dev/null; then
            printf 'Rollback incomplete; recovery data retained at %s\n' "$stage" >&2
            return 1
        fi
        rm -rf -- "$stage"
        return 1
    fi
    if ! _upkg_refresh_db "$repo_dir" "$dbbase"; then
        printf 'Database refresh failed after add; restoring the saved repository state.\n' >&2
        if ! rm -f -- "$repo_dir/$fname" "$repo_dir/$fname.sig"; then
            printf 'Rollback incomplete; could not remove new package files. Recovery data retained at %s\n' "$stage" >&2
            return 1
        fi
        if ! _upkg_restore_snapshot "$backup" "$repo_dir" "$dbarchive" "$dbbase" 2>/dev/null; then
            printf 'Rollback incomplete; recovery data retained at %s\n' "$stage" >&2
            return 1
        fi
        rm -rf -- "$stage"
        return 1
    fi

    trap - INT TERM HUP
    rm -rf -- "$stage"

    # Keep the source until the package and repository database are committed.
    # Do not consume a build that was replaced or changed during promotion.
    if [[ -e "$newpkg" || -L "$newpkg" ]]; then
        if ! current_stamp=$(stat -c "$source_stat_format" -- "$newpkg") ||
           [[ "$current_stamp" != "$source_stamp" ]]; then
            printf 'Package promoted, but the build artifact changed or could not be checked; left in place: %s\n' "$newpkg" >&2
        elif ! rm -- "$newpkg"; then
            printf 'Package promoted, but could not remove the build artifact: %s\n' "$newpkg" >&2
        fi
    fi
    printf 'Promoted %s (%s) into %s\n' "$pkg" "$arch" "$repo_dir"
    )
}
