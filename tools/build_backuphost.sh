#!/bin/sh
# Backup (shell/backup.p) as a Linux program (build/backup-host), for tests/test_backup.py: the same source as in the desktop, with
# the kernel's own sealing and sums, NeSecure's password key and the apps' file tree.
set -e
cd "$(dirname "$0")/.."
PL=${PTYPE:-../P-Language}
PC=${PC:-$PL/bootstrap/pc-x86_64}
D=build/backuphost
mkdir -p $D
python3 kernel/gen_tls.py | sed -n '/^fn ed_consts/q;p' > $D/shak.p
sed -n '/^; ---- SHA-512/q;p' kernel/sha.p > $D/sha.p
sed -n '/^; ---- the recovery key/q;/^fn crypt_sector/q;p' boot/crypto.p | sed -e 's/^static AMEM .*/static AMEM 1048576/' -e 's/^const KDF_MAXMEM .*/const KDF_MAXMEM 1024/' > $D/kdf.p
python3 boot/gentexts.py $D/texts.p
{ echo 'static SHK 544'; sed -n '/^fn sha_k /,/^endfn/p;/^fn sha_h /,/^endfn/p' $D/texts.p; } > $D/shab.p
sed -n '/^fn hchacha/,/^endfn/p' kernel/vol.p > $D/hchacha.p
echo 'static V2X 64' >> $D/hchacha.p
sed -n '/^; -* seed content/q;p' apps/vfs.p > $D/vfs.p
cat $D/vfs.p shell/backupc.p shell/backup.p tests/backup_host.p > $D/compact.p
python3 "$PL/bin/p" op $D/compact.p -o $D/core.p
cat $D/shak.p $D/sha.p kernel/aead.p $D/hchacha.p boot/argon2.p $D/shab.p $D/kdf.p $D/core.p > $D/all.p
python3 tools/mark_os.py $D/all.p $D/os.p
"$PC" < $D/os.p > build/backup-host || { echo "build_backuphost: pc failed:" >&2; head -c 300 build/backup-host >&2; echo >&2; exit 1; }
chmod +x build/backup-host
echo "built build/backup-host ($(wc -c < build/backup-host) bytes)"
