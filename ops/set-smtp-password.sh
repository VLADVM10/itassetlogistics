#!/bin/sh
# Writes the mailbox password for the request form into /_private/config.php and checks that the
# SMTP server accepts it (log in only, no email is sent). The password is typed here, never shown,
# never passed on the command line and never stored anywhere else.
#
#   ssh -t itassetlogistics ~/itassetlogistics-app/set-smtp-password.sh
set -eu
APP=/var/www/ch8218ab46/www/itassetlogistics.com/_private
cd "$APP"
# the CLI default here is PHP 7.4; the site and its vendor/ need 8.1 (same as ops/pull-deploy.sh)
PHP=/opt/alt/php81/usr/bin/php

printf 'Пароль від скриньки %s (символи не відображаються): ' \
  "$($PHP -r '$c = require "config.php"; echo $c["smtp"]["username"];')"
stty -echo
read -r PW
stty echo
printf '\n'
[ -n "$PW" ] || { echo 'Порожній пароль, нічого не змінено.'; exit 1; }

cp -p config.php "config.php.bak-$(date +%Y%m%d-%H%M%S)"
PW="$PW" $PHP -r '
  $f = "config.php";
  $s = file_get_contents($f);
  # the value is "..." in config.example.php and \x27...\x27 after this script has written it once (var_export)
  $s = preg_replace("/(\"password\"\s*=>\s*)(?:\"[^\"]*\"|\x27(?:[^\x27\\\\]|\\\\.)*\x27)/", "\${1}" . var_export(getenv("PW"), true), $s, 1, $n);
  if ($n !== 1) { fwrite(STDERR, "У config.php не знайдено рядок password.\n"); exit(1); }
  file_put_contents($f, $s);
'
unset PW
$PHP -l config.php >/dev/null

$PHP -r '
  require "vendor/autoload.php";
  $c = (require "config.php")["smtp"];
  $m = new PHPMailer\PHPMailer\PHPMailer(true);
  $m->isSMTP();
  $m->Host = $c["host"]; $m->Port = $c["port"]; $m->SMTPSecure = $c["secure"];
  $m->SMTPAuth = true; $m->Username = $c["username"]; $m->Password = $c["password"];
  try { $m->smtpConnect(); $m->smtpClose(); echo "Готово: пароль збережено, SMTP-сервер його прийняв.\n"; }
  catch (Throwable $e) { echo "Пароль збережено, але SMTP-сервер його не прийняв: ", $m->ErrorInfo ?: $e->getMessage(), "\n"; exit(2); }
'
