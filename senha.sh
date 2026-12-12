#!/bin/zsh
# Nunca ligue o xtrace neste script: a senha nao pode aparecer no terminal nem no log.
set +o xtrace
set +x
set -euo pipefail

# Uso:
#   senha.sh digitar
#   senha.sh digitar --enter
#   senha.sh sudo <comando...>
#
# A senha fica no Chaveiro do macOS. Nome do item: variavel
# MAC_CONECTOR_KEYCHAIN_ITEM (padrao: mac-conector-senha). Conta: variavel
# MAC_CONECTOR_KEYCHAIN_ACCOUNT (padrao: o usuario atual, $USER).
# Digitar ou usar no sudo so acontece quando o usuario pede.

SERVICE="${MAC_CONECTOR_KEYCHAIN_ITEM:-mac-conector-senha}"
ACCOUNT="${MAC_CONECTOR_KEYCHAIN_ACCOUNT:-${USER}}"
DIR="$(cd "$(dirname "$0")" && pwd)"

usage() {
  echo "Uso: senha.sh digitar"
  echo "     senha.sh digitar --enter"
  echo "     senha.sh sudo <comando...>"
  exit 1
}

msg_criar() {
  echo "Ainda nao tem senha guardada no Chaveiro do Mac."
  echo "Para guardar, rode isto no Terminal (o Mac pede a senha e ela nao aparece no chat):"
  echo "  security add-generic-password -a \"\$ACCOUNT\" -s ${SERVICE} -w"
  echo "Se ja existir uma e voce quiser trocar, apague antes:"
  echo "  security delete-generic-password -a \"\$ACCOUNT\" -s ${SERVICE}"
}

# So confere se o item existe. Sem -w, nao le o segredo.
item_existe() {
  /usr/bin/security find-generic-password -a "$ACCOUNT" -s "$SERVICE" >/dev/null 2>&1
}

ler_senha() {
  # stdout fica so na variavel do chamador; nada vai para a tela.
  /usr/bin/security find-generic-password -a "$ACCOUNT" -s "$SERVICE" -w
}

if [[ $# -lt 1 ]]; then
  usage
fi

cmd="$1"
shift

case "$cmd" in
  digitar)
    enter=0
    if [[ "${1:-}" == "--enter" ]]; then
      enter=1
    elif [[ -n "${1:-}" ]]; then
      echo "Opcao nao reconhecida: $1" >&2
      usage
    fi
    if ! item_existe; then
      msg_criar
      exit 1
    fi
    senha=""
    if ! senha="$(ler_senha)"; then
      unset senha
      echo "Nao consegui ler a senha no Chaveiro." >&2
      msg_criar
      exit 1
    fi
    # A senha vai no stdin do osascript, nunca em argv, arquivo ou eco.
    if ! printf '%s' "$senha" | /usr/bin/osascript -l JavaScript "${DIR}/senha-digitar.js" "$enter"; then
      unset senha
      echo "Nao consegui digitar a senha. Janelas de administrador do macOS as vezes recusam digitacao automatica." >&2
      exit 1
    fi
    unset senha
    ;;
  sudo)
    if [[ $# -lt 1 ]]; then
      echo "Falta o comando para o sudo." >&2
      usage
    fi
    if ! item_existe; then
      msg_criar
      exit 1
    fi
    senha=""
    if ! senha="$(ler_senha)"; then
      unset senha
      echo "Nao consegui ler a senha no Chaveiro." >&2
      msg_criar
      exit 1
    fi
    # sudo -S le a senha do stdin; -p '' evita o prompt Password: na tela.
    set +e
    printf '%s\n' "$senha" | /usr/bin/sudo -S -p '' "$@"
    ec=$?
    set -e
    unset senha
    exit "$ec"
    ;;
  ajuda|help|-h|--help)
    usage
    ;;
  *)
    echo "Comando nao reconhecido: $cmd" >&2
    usage
    ;;
esac
