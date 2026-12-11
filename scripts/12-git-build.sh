#!/usr/bin/env bash
# Build and install upstream git from source into /usr/local (Debian trixie ships 2.47; why: notes/git-performance.md).
# /usr/local/bin precedes /usr/bin in PATH and in sudo's secure_path, so b4, IDEs over ssh and Armbian's compile.sh use it.
# Undo (git has no uninstall target): sudo rm -rf /usr/local/bin/git* /usr/local/bin/scalar /usr/local/libexec/git-core
#   /usr/local/share/git-core /usr/local/share/perl5/Git* /usr/local/share/git-gui /usr/local/share/locale/*/LC_MESSAGES/git.mo
#
# Usage: [DRY_RUN=0] scripts/12-git-build.sh <tag>        eg. v2.56.1
#   Source: $LINUXDEV_ROOT/git-src (shallow, one tag at a time) from https://github.com/git/git.git
#   Needs: gcc make libcurl4-gnutls-dev libexpat1-dev zlib1g-dev libssl-dev gettext; libpcre2-dev optional (git grep -P).
#   No man pages are built (asciidoc); `git help` shows the Debian 2.47 pages.
#   A short build; run it through 40-tmux-run.sh anyway.
source "$(dirname "$0")/lib.sh"

tag="${1:-}"
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "usage: $0 <tag>   (eg. v2.56.1; latest: git ls-remote --tags https://github.com/git/git 'v2.*')"
src="$LINUXDEV_ROOT/git-src"
url=https://github.com/git/git.git

missing=()
for p in gcc make libcurl4-gnutls-dev libexpat1-dev zlib1g-dev libssl-dev gettext; do
	dpkg-query -W -f='${Status}' "$p" 2> /dev/null | grep -q 'ok installed' || missing+=("$p")
done
((${#missing[@]})) && die "missing build deps: sudo apt install ${missing[*]}"
opts=(prefix=/usr/local NO_TCLTK=1)
if dpkg-query -W -f='${Status}' libpcre2-dev 2> /dev/null | grep -q 'ok installed'; then
	opts+=(USE_LIBPCRE2=1)
else
	info "libpcre2-dev not installed: building without git grep -P"
fi

dry_run_banner
info "installed now: $(command -v git) $(git --version)"
if [[ ! -d "$src/.git" ]]; then
	run git init -q "$src"
	run git -C "$src" remote add origin "$url"
fi
run git -C "$src" fetch -q --depth 1 origin "refs/tags/$tag:refs/tags/$tag"
run git -C "$src" -c advice.detachedHead=false checkout -q -f "$tag"
run git -C "$src" clean -qfdx
run make -C "$src" -j"$(nproc)" "${opts[@]}" all
run sudo make -C "$src" "${opts[@]}" install
[[ "$DRY_RUN" == 0 ]] && ok "now: $(hash -r; command -v git) $(/usr/local/bin/git --version)"
exit 0
