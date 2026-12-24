# Ilha Dinâmica: status dos robôs e botão de pânico

Janelinha nativa (Swift + AppKit, só frameworks da Apple) que aparece no topo da tela quando um robô está agindo no Mac, com o nome do robô, a ação atual e um botão **Parar**. Quando ninguém está agindo, fica oculta.

- **Botão Parar** (1 clique): liga o modo pânico. Enquanto ele estiver ligado, o `macax` recusa qualquer ação com a mensagem "Pausado pelo botão de pânico no Mac. Use resume para retomar.". A Ilha mostra "Pausado" com um botão **Retomar**.
- **Atalho global ⌘⇧.** (Command + Shift + ponto): liga ou desliga o pânico. Usa o registro de atalhos do sistema; se não puder ser registrado, a Ilha continua funcionando pelo botão e pelos comandos.
- **Some sozinha:** depois de 5 segundos sem novos avisos (ajustável com `--ttl`). No modo pânico ela fica visível até alguém retomar.
- **Log local diário:** cada aviso grava uma linha em `~/.mac-conector/logs/AAAA-MM-DD.jsonl` com `timestamp`, `bot`, `action` e `status`. Não grava texto digitado, teclas nem senhas.

## Compilar

~~~
cd ilha
swiftc -O -swift-version 5 ilha.swift -o mac-ilha
~~~

## Usar

~~~
./mac-ilha daemon                                              # roda a Ilha (normalmente pelo LaunchAgent)
./mac-ilha show --bot "Meu Robô" --action "Lendo tela..."       # mostra; --ttl 8 muda o tempo até sumir
./mac-ilha hide
./mac-ilha panic                                               # liga o pânico
./mac-ilha resume                                              # desliga o pânico
./mac-ilha status                                              # JSON: visível, pânico, atalho, último aviso
./mac-ilha log --bot "Meu Robô" --action "Terminou" --status ok # só registra no log do dia
~~~

Os comandos falam com a Ilha pelo socket `~/.mac-conector/ilha.sock`. Se a Ilha não estiver rodando, `panic`, `resume` e `log` continuam funcionando por arquivo, e o `macax` grava o log direto.

O pânico fica marcado no arquivo `~/.mac-conector/panic`. O `macax` confere esse arquivo antes de cada ação e durante o `wait_for`.

## Iniciar no login (LaunchAgent)

Salve como `~/Library/LaunchAgents/com.mac-conector.ilha.plist`, trocando `/CAMINHO/PARA/mac-conector` pela pasta onde você clonou o repositório:

~~~xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.mac-conector.ilha</string>
  <key>ProgramArguments</key>
  <array>
    <string>/CAMINHO/PARA/mac-conector/ilha/mac-ilha</string>
    <string>daemon</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Interactive</string>
  <key>LimitLoadToSessionType</key><string>Aqua</string>
</dict>
</plist>
~~~

Depois:

~~~
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.mac-conector.ilha.plist
~~~

Para tirar: `launchctl bootout gui/$(id -u)/com.mac-conector.ilha`.

## Integração com o macax

O `macax` avisa a Ilha no começo e no fim de cada ação, com limite de uns 50 ms para não atrasar. O nome do robô vem do campo `"bot"` no comando ou da variável `MAC_CONECTOR_BOT`; sem nenhum dos dois, aparece "Robô".
