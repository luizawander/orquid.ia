#!/usr/bin/env bash
set -u

SERVICE="${1:-}"
PROJECT_DIR="${2:-}"

if [ -z "$SERVICE" ] || [ -z "$PROJECT_DIR" ]; then
  echo "[ERRO] Uso: run-service.sh <backend|mobile> <project_dir>"
  read -r -p "Pressione Enter para fechar..."
  exit 1
fi

# Carrega nvm (se instalado) para garantir Node/npm do Linux em vez do Windows
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [ -s "$NVM_DIR/nvm.sh" ]; then
  # shellcheck source=/dev/null
  . "$NVM_DIR/nvm.sh"
fi

case "$SERVICE" in
  backend)
    printf '\033]0;Herbar.ia - Backend (NestJS)\007'
    cd "$PROJECT_DIR/backend" || exit 1
    echo "=== Herbar.ia Backend (NestJS) ==="
    echo "Node: $(which node) ($(node -v))"
    npm run start:dev
    ;;
  mobile)
    printf '\033]0;Herbar.ia - Mobile (Expo USB)\007'
    cd "$PROJECT_DIR/mobile" || exit 1
    echo "=== Herbar.ia Mobile (Expo USB --localhost) ==="
    echo "Node: $(which node) ($(node -v))"
    npx expo start --localhost
    ;;
  *)
    echo "[ERRO] Servico desconhecido: $SERVICE"
    ;;
esac

echo ""
read -r -p "[Processo encerrado] Pressione Enter para fechar..."
