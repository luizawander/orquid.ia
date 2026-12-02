# Comandos Úteis — Ambiente Dev USB (Herbar.ia)

Cola rápida para subir, reconectar e diagnosticar o ambiente local (**Android via USB + WSL2 + Docker**).

---

## 1. Automação (`dev-usb.ps1` — PowerShell do Windows)

| Comando | Para que serve |
| :--- | :--- |
| `powershell -ExecutionPolicy Bypass -File .agent/skills/iniciar-dev-usb/scripts/dev-usb.ps1` | **Subida completa:** valida `adb`, cria túneis `3000` e `8081`, garante Docker no ar e abre os terminais do Backend e Mobile |
| `powershell -ExecutionPolicy Bypass -File .agent/skills/iniciar-dev-usb/scripts/dev-usb.ps1 -UseWindowsTerminal` | Igual ao acima, abrindo Backend e Mobile em **painéis lado a lado** no Windows Terminal |
| `powershell -ExecutionPolicy Bypass -File .agent/skills/iniciar-dev-usb/scripts/dev-usb.ps1 -ReverseOnly` | **Só refaz os túneis USB** (`3000` e `8081`) — use quando desconectar/reconectar o cabo com os servidores já abertos |
| `powershell -ExecutionPolicy Bypass -File .agent/skills/iniciar-dev-usb/scripts/dev-usb.ps1 -SkipDocker` | Sobe tudo **pulando** a verificação do Docker Desktop |
| `powershell -ExecutionPolicy Bypass -File Z:\home\luiza\projetos\herbaria\.agent\skills\iniciar-dev-usb\scripts\dev-usb.ps1` | Roda a subida completa a partir de **qualquer pasta** do PowerShell |

---

## 2. ADB / Cabo USB (PowerShell do Windows)

| Comando | Para que serve |
| :--- | :--- |
| `adb devices` | Lista celulares conectados (precisa terminar em `device`; se aparecer `unauthorized`, aceite o pop-up no celular) |
| `adb reverse tcp:3000 tcp:3000` | Cria o túnel USB da API NestJS (`127.0.0.1:3000` do celular → `localhost:3000` do PC) |
| `adb reverse tcp:8081 tcp:8081` | Cria o túnel USB do Expo/Metro (`127.0.0.1:8081` do celular → `localhost:8081` do PC) |
| `adb reverse --list` | Mostra todos os túneis USB ativos no momento |
| `adb reverse --remove-all` | Remove todos os túneis `adb reverse` ativos |
| `adb kill-server; adb start-server; adb devices` | Reinicia o servidor do `adb` quando o celular trava em `unauthorized` ou some da lista |
| `winget install Google.PlatformTools` | Instala o `adb` em uma máquina Windows nova (requer abrir um novo PowerShell depois) |

---

## 3. Docker — PostgreSQL e Redis (PowerShell ou WSL, na raiz do projeto)

| Comando | Para que serve |
| :--- | :--- |
| `docker compose up -d` | Sobe PostgreSQL (`:5432`) e Redis (`:6379`) em segundo plano |
| `docker compose ps` | Verifica se `herbaria-postgres` e `herbaria-redis` estão `Up (healthy)` |
| `docker compose logs -f` | Acompanha os logs em tempo real do PostgreSQL e do Redis (`Ctrl+C` para sair) |
| `docker compose down` | Para e remove os containers (mantém os dados salvos nos volumes Docker) |

---

## 4. Backend NestJS (Terminal WSL — `~/projetos/herbaria/backend`)

| Comando | Para que serve |
| :--- | :--- |
| `npm run start:dev` | Sobe a API NestJS em modo desenvolvimento com hot-reload (`0.0.0.0:3000`) |
| `npm run build` | Compila o TypeScript para `backend/dist/` |
| `npm test` | Roda os testes unitários (Jest) |
| `curl http://localhost:3000/health` | Testa rapidamente se o backend está respondendo no PC |

---

## 5. Mobile Expo (Terminal WSL — `~/projetos/herbaria/mobile`)

| Comando | Para que serve |
| :--- | :--- |
| `npx expo start --localhost` | Sobe o Metro/Expo apontando para `127.0.0.1:8081` (obrigatório para funcionar via cabo USB) |
| `npx expo start --localhost --clear` | Igual ao acima, **limpando o cache** do Metro (útil após mudar `.env` ou instalar pacotes) |
| `npm run typecheck` | Valida a tipagem TypeScript (`tsc --noEmit`) sem rodar o app |

**Atalhos dentro do terminal do Expo rodando:**
- **`r`** — recarrega o app no celular.
- **`Ctrl+C`** — encerra o servidor do Expo.

---

## 6. URLs para testar direto no celular

| Endereço | Onde abrir | Resultado esperado |
| :--- | :--- | :--- |
| `http://127.0.0.1:3000/health` | Chrome do celular | JSON `{"status":"ok","service":"herbaria-backend",...}` |
| `exp://127.0.0.1:8081` | Expo Go → *Enter URL manually* | Abre o app Herbar.ia conectado ao backend |

---

## 7. Checklist rápido se o celular não conectar (Samsung / Android)

1. **Modo USB:** notificação USB → **Transferring files / Android Auto** *(nunca `Charging phone only`)*.
   - *Para fixar:* **Settings → Developer options → Default USB configuration → Transferring files / Android Auto**.
2. **Depuração USB:** **Settings → Developer options → USB debugging** ligado *(se travar, desligue e ligue novamente)*.
3. **Auto Blocker (Samsung):** **Settings → Security and privacy → Auto Blocker** precisa estar **desativado** para o `adb` via cabo funcionar.
4. **Conferir portas no WSL:** `ss -tlnp | grep -E ':(3000|8081)'` mostra se NestJS (`3000`) e Expo (`8081`) estão realmente escutando.
