#!/bin/sh
# Run from preseed.cfg's partman/early_command (after the keyboard layout is
# chosen, before the disk is touched): suggests a random word passphrase for
# the disk and for the login, both editable. The disk passphrase goes to
# partman; the login password is applied by late_command from $OUT, because
# the account is created before this runs.
#
# Only tools of the installer's busybox may be used here (no shuf, od).
# Nothing may be printed to stdout: it belongs to debconf.
. /usr/share/debconf/confmodule

DIR="${CB_DIR:-/cdrom/cyberbeest-files}"
OUT="${CB_OUT:-/tmp/cyberbeest-login}"
[ -e "$OUT" ] && exit 0

debconf-loadtemplate cyberbeest "$DIR/passwords.templates"

ask() { # question
	db_fset "$1" seen false
	db_input critical "$1" || true
	db_go
}

until ask cyberbeest/password-language; do :; done
db_get cyberbeest/password-language
case "$RET" in Deutsch) lang=de ;; *) lang=en ;; esac
list="$DIR/wordlists/wordlist_$lang.txt"

word() {
	hex=$(dd if=/dev/urandom bs=16 count=1 2>/dev/null | md5sum | cut -c1-8)
	sed -n "$((0x$hex % 7776 + 1))p" "$list" | awk '{print $2}'
}

choose() { # question minimum suggestion; result in $RET
	db_set "$1" "$3"
	while :; do
		ask "$1" || continue
		db_get "$1"
		[ "${#RET}" -ge "$2" ] && break
		db_set "$1" "$3"
	done
}

choose "cyberbeest/disk-$lang" 8 "$(word)-$(word)-$(word)"
disk=$RET
choose "cyberbeest/login-$lang" 5 "$(word)-$(word)"
login=$RET

for q in partman-crypto/passphrase partman-crypto/passphrase-again; do
	db_set "$q" "$disk"
	db_fset "$q" seen true
done

(umask 077; printf '%s' "$login" > "$OUT")

# string values would otherwise end up in the installed system's /var/log/installer
db_set "cyberbeest/disk-$lang" ""
db_set "cyberbeest/login-$lang" ""
