---
name: iniciar-dev-usb
description: >-
  Automatiza a subida do ambiente de desenvolvimento local do Herbar.ia via
  cabo USB (Android + WSL2): verifica o celular no adb, cria os túneis
  `adb reverse` (portas 3000 e 8081), garante PostgreSQL e Redis no Docker e
  abre o backend NestJS e o Expo (`--localhost`) em painéis do Windows Terminal.
  Use quando o usuário pedir para subir/iniciar o ambiente dev, conectar o
  celular via USB ou refazer o túnel `adb reverse`.
---

# Iniciar Ambiente Dev via Cabo USB (Android + WSL2)

Esta skill automatiza toda a rotina de subida local do **Herbar.ia** usando cabo USB (`adb reverse`), evitando problemas de rede NAT do WSL2 e Firewall do Windows.

## Pré-requisitos (uma única vez)

- Celular Android conectado por **cabo USB de dados**, com **USB debugging** ativado em *Developer options* e modo USB em **Transferring files / Android Auto**.
- `adb` instalado no Windows (`winget install Google.PlatformTools`).
- **Docker Desktop** aberto no Windows.

## Como executar

### Direto no PowerShell do Windows (usuário)
Execute o script auxiliar [dev-usb.ps1](./scripts/dev-usb.ps1) a partir da raiz do repositório:

```powershell
powershell -ExecutionPolicy Bypass -File .agent/skills/iniciar-dev-usb/scripts/dev-usb.ps1
```

### Executado pelo agente (via `run_command`)
> **Importante para o agente:** este script interage com USB (`adb`), Docker Desktop, WSL e abre janelas de terminal para o usuário. Execute sempre com **`BypassSandbox: true`** e **`IsDaemon: true`** passando a flag **`-Wait`** (caso contrário, ao encerrar o `run_command`, o sistema fecha os processos filhos recém-abertos):

```powershell
powershell -ExecutionPolicy Bypass -File .agent/skills/iniciar-dev-usb/scripts/dev-usb.ps1 -Wait
```

*(Para `-ReverseOnly`, não precisa de `IsDaemon: true` nem de `-Wait`, pois o comando termina imediatamente.)*

### Flags úteis

- **Subida completa (padrão):** verifica `adb`, aplica `adb reverse` (`3000` e `8081`), sobe PostgreSQL/Redis se necessário e abre dois terminais WSL (via [run-service.sh](./scripts/run-service.sh), carregando o `nvm` do Linux) para `backend` (`npm run start:dev`) e `mobile` (`npx expo start --localhost`). Se alguma porta já estiver em uso, pula a abertura duplicada daquele serviço.
- **`-Wait`:** mantém o script aguardando enquanto os terminais abertos estiverem em execução (obrigatório quando disparado pelo agente com `IsDaemon: true`).
- **`-UseWindowsTerminal`:** abre em painéis divididos do Windows Terminal (`wt.exe`) quando executado manualmente no PowerShell do usuário.
- **`-ReverseOnly`:** apenas refaz `adb reverse tcp:3000 tcp:3000` e `adb reverse tcp:8081 tcp:8081` (ideal quando o cabo USB desconectou enquanto os servidores já estavam rodando):
  ```powershell
  powershell -ExecutionPolicy Bypass -File .agent/skills/iniciar-dev-usb/scripts/dev-usb.ps1 -ReverseOnly
  ```
- **`-SkipDocker`:** pula a verificação/inicialização do Docker Compose.
- **`-WslDistro <nome>`:** especifica uma distribuição WSL caso a padrão não seja a do projeto.

## Referência rápida para o usuário

- Lista completa de comandos do dia a dia (script, ADB, Docker, NestJS, Expo e checklist Samsung): [comandos-uteis.md](./references/comandos-uteis.md).

## Validação no celular

1. **API NestJS:** abrir `http://127.0.0.1:3000/health` no navegador do celular → deve retornar JSON com `"status": "ok"`.
2. **App Mobile (Expo Go):** escanear o QR Code exibido no painel do Expo ou usar *Enter URL manually* com `exp://127.0.0.1:8081`.

## Troubleshooting rápido

- **`unauthorized` no `adb devices`:**
  1. Desbloqueie a tela do celular e confirme que o modo USB está em **Transferring files / Android Auto** (não *Charging phone only*).
  2. Em aparelhos Samsung recentes, desative **Settings → Security and privacy → Auto Blocker**.
  3. Aceite o pop-up **"Allow USB debugging?"** (marque *Always allow from this computer*).
  4. Se o pop-up não aparecer, rode `adb kill-server; adb start-server; adb devices`.
- **Nenhum dispositivo encontrado:** confira se o cabo transfere dados (não apenas carga) e se *USB debugging* está ativo.
- **Celular não abre o QR Code:** confirme que o Expo foi iniciado com `--localhost` (gerando `exp://127.0.0.1:8081`) e que o túnel `8081` aparece em `adb reverse --list`.
