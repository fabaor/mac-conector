🇺🇸 [English version](README.md)

# mac-conector

Scripts leves de shell (zsh) e AppleScript que ficam por cima do acesso nativo do Grok Bot ao terminal do Mac. Com eles, o Grok Bot consegue:

- **tirar print da tela** (`print.sh`);
- **ler informações do Mac** sem mudar nada: Wi-Fi, bateria, armazenamento, versão, telas, compartilhamento e Tailscale (`ler.sh`);
- **abrir painéis dos Ajustes do Sistema** pelo nome (`abrir-ajuste.sh`);
- **ler a janela da frente** (app, título, botões e campos) e, com o seu OK, trazer um app para a frente, clicar ou digitar usando a Acessibilidade do macOS (`ui.sh`);
- **usar uma senha guardada no Chaveiro do macOS**, só quando você pedir, para digitar num campo ou no `sudo`, sem gravar a senha em arquivo (`senha.sh`);
- **ler e usar qualquer app do Mac em milissegundos** pela Acessibilidade do macOS, com o ajudante nativo `macax`, escrito em Swift (`nativo/`).

Não instala nada e não usa Homebrew nem npm: só ferramentas que já vêm no macOS.

## O que você precisa

- macOS (os Ajustes foram mapeados no macOS 27; em versões anteriores algum painel pode abrir em outro lugar).
- O app do Grok Bot instalado e aberto no Mac, que é por onde os comandos chegam ao terminal.

## Permissões do macOS

Em **Ajustes do Sistema → Privacidade e Segurança**:

1. **Gravação de Tela e Áudio do Sistema** → ligue o Grok Bot. Necessário para o `print.sh`.
2. **Controle do Dispositivo e Acesso a Dados** → ligue o Grok Bot. É a permissão que antes se chamava Acessibilidade, necessária para ler botões, clicar e digitar (`ui.sh`, `macax` e `senha.sh digitar`). Se o Grok Bot não aparecer na lista, use o botão **+** para adicioná-lo.

Atalhos para abrir esses painéis:

```
./abrir-ajuste.sh gravacao-tela
./abrir-ajuste.sh controle-dispositivo
```

Depois de liberar uma permissão, pode ser preciso fechar e abrir o Grok Bot de novo.

## Como instalar

```
git clone https://github.com/fabaor/mac-conector.git
cd mac-conector
chmod +x *.sh
```

Você pode colocar a pasta em qualquer lugar. Os scripts acham os arquivos auxiliares (`ui.applescript` e `senha-digitar.js`) pela própria pasta, então funcionam de qualquer diretório.

## Uso

### `print.sh`

Tira um print da tela (sem som), reduz para no máximo 1400 px e salva em `~/.grokbot-tmp/print.png`.

```
./print.sh
./print.sh ~/Desktop/print.png
```

### `ler.sh`

Só lê informações, sem mudar nada.

```
./ler.sh lista
./ler.sh wifi
./ler.sh bateria
./ler.sh tudo
```

Temas: `wifi`, `bateria`, `armazenamento`, `versao`, `tela`, `compartilhamento`, `tailscale`, `tudo`.

O nome da rede Wi-Fi pode vir oculto pelo macOS, mesmo com a conexão ativa. O tema `tailscale` mostra o status da sua rede Tailscale (nomes e endereços dos aparelhos), então não compartilhe essa saída publicamente.

### `abrir-ajuste.sh`

Abre um painel dos Ajustes do Sistema pelo nome.

```
./abrir-ajuste.sh lista
./abrir-ajuste.sh wifi
./abrir-ajuste.sh gravacao-tela
./abrir-ajuste.sh controle-dispositivo
```

Nomes: `wifi`, `bluetooth`, `rede`, `bateria`, `tela` (ou `telas`), `som`, `notificacoes`, `privacidade`, `acessibilidade`, `gravacao-tela`, `controle-dispositivo`, `compartilhamento`, `geral`, `atualizacao`, `armazenamento`, `usuarios`, `teclado`, `mouse`, `trackpad`, `dock`, `aparencia`, `login` (ou `itens-inicio`), `vpn`, `icloud`, `apple-id`.

Atenção aos três que se confundem:

- `acessibilidade` abre o painel **Acessibilidade** (VoiceOver, zoom etc.).
- `controle-dispositivo` abre **Controle do Dispositivo e Acesso a Dados**, em Privacidade e Segurança.
- `gravacao-tela` abre **Gravação do Áudio do Sistema e da Tela**, no mesmo lugar.

O painel `mouse` só aparece nos Ajustes quando um mouse está conectado.

### `ui.sh`

Lê ou usa a janela que está na frente.

```
./ui.sh janela
./ui.sh ativar "System Settings"
./ui.sh clicar "Geral"
./ui.sh digitar "texto"
```

`janela` lista o app da frente, o nome da janela e os botões e elementos visíveis (lista cortada em 200 itens; campos de senha aparecem sem o valor). Nos Ajustes do Sistema, os itens da barra lateral quase nunca expõem o nome; o script traduz o identificador, então `Geral`, `Wi-Fi`, `Privacidade e Seguranca` etc. aparecem e podem ser clicados.

`ativar` traz um app para a frente. Use isso antes de clicar, para não acertar outra janela.

`ui.sh numerar` tira um print da janela da frente com os elementos clicáveis numerados, e `ui.sh clicar-numero <N>` clica no item `N`. Os dois usam o `macax` (precisa estar compilado); com um nome de app, `ui.sh numerar "Finder"` usa a janela desse app.

### `senha.sh`

Usa uma senha que **você mesmo** guardou no Chaveiro do macOS e, só quando você pedir, digita no campo da frente ou usa no `sudo`.

Primeiro, guarde a senha no Terminal. O Mac pede a senha e ela não aparece na tela nem no chat:

```
security add-generic-password -a "$USER" -s mac-conector-senha -w
```

Depois:

```
./senha.sh digitar
./senha.sh digitar --enter
./senha.sh sudo <comando...>
```

`digitar` coloca a senha no campo que estiver selecionado. `--enter` aperta Return no final. `sudo` encaminha a senha para um comando administrativo.

A senha nunca é impressa, gravada em arquivo nem passada na linha de comando: ela vai pelo stdin.

Se quiser outro nome de item no Chaveiro, defina as variáveis:

```
export MAC_CONECTOR_KEYCHAIN_ITEM="outro-nome"      # padrão: mac-conector-senha
export MAC_CONECTOR_KEYCHAIN_ACCOUNT="$USER"        # padrão: o usuário atual
```

Para trocar ou remover a senha guardada:

```
security delete-generic-password -a "$USER" -s mac-conector-senha
```

Janelas de administrador do macOS às vezes recusam digitação automática; nesse caso use o `sudo` deste script, ou digite você mesmo.

### `macax` (novo, em Swift)

O `macax` é um ajudante nativo, escrito em Swift e usando só frameworks da Apple, que lê e usa qualquer app do Mac pela árvore de Acessibilidade (AX). Ele faz o mesmo tipo de coisa que o `ui.sh`, mas muito mais rápido: o `ui.sh` usa osascript/System Events e leva segundos (às vezes dezenas de segundos) para ler uma janela, enquanto o `macax` responde em milissegundos e não precisa de nenhum processo rodando em segundo plano.

O código-fonte fica em [`nativo/macax.swift`](nativo/macax.swift). O binário compilado não vem no repositório: você compila no seu Mac.

**Compilar.** Precisa do `swiftc`, que vem com as Ferramentas de Linha de Comando do Xcode (`xcode-select --install`, se ainda não estiverem instaladas):

```
cd nativo
swiftc -O -swift-version 5 macax.swift -o macax
```

**Permissões.** As mesmas do `ui.sh`: **Controle do Dispositivo e Acesso a Dados** (a antiga Acessibilidade) para ler e usar os apps, e **Gravação de Tela e Áudio do Sistema** só para a ação `ocr`. A ação `status` mostra se as duas estão liberadas para quem roda o comando.

**Formato.** Cada comando é um JSON, passado como argumento ou pelo stdin. A resposta também é JSON: `{"action","ok","ms","data"}` ou `{"action","ok":false,"ms","error"}`. Use `--pretty` para ler mais fácil.

```
cd nativo
./macax '{"action":"status"}'
./macax '{"action":"apps"}'
./macax --pretty '{"action":"windows","app":"Finder"}'
```

**Ações:**

| ação | o que faz |
|---|---|
| `status` | mostra as permissões e a versão |
| `apps` | lista os apps abertos |
| `open_app` | abre um app e espera a janela aparecer |
| `windows` | lista as janelas |
| `tree` | mostra a árvore de Acessibilidade da janela |
| `find` | procura elementos por tipo (`role`) e/ou texto (`title`) |
| `press` | aperta um botão ou item (`dry:true` só mostra o que apertaria) |
| `focus` | foca um elemento ou traz o app e a janela para a frente |
| `type` | digita um texto |
| `key` | aperta um atalho, como `cmd+n`, `return` ou `tab` |
| `menu` | lista a barra de menus; com `press:true` executa o item |
| `wait_for` | espera um elemento aparecer (ou sumir) |
| `enable_ax` | liga a Acessibilidade completa em apps Electron (já é automático) |
| `ocr` | lê o texto da tela com o Vision da Apple |
| `click_at` | clica em um ponto da tela (plano B para apps sem Acessibilidade) |
| `numbered_screenshot` | print da janela com os elementos clicáveis numerados; salva a imagem e o mapa dos números |
| `click_number` | clica no item `number` do último print numerado |
| `sleep` | espera alguns milissegundos |

**Novidades do macax**

- **Cliques numerados:** `numbered_screenshot` salva um print da janela com os elementos clicáveis numerados (em `~/.grokbot-tmp/cliques-numerados.png`) e `click_number` clica no item `number`. Se houver um diálogo, folha ou painel Abrir/Salvar aberto, ele numera o modal, não a janela de trás.
- **Painéis Abrir/Salvar:** `type` e `key` agora funcionam dentro desses painéis e de diálogos abertos. Se a digitação não entrar, o `type` cola com Cmd+V e restaura a área de transferência.
- `open_app` traz o app para a frente (desligue com `activate:false`).

**Lote (batch).** Vários passos numa chamada só. Os campos de fora, como `app`, valem de padrão para todos os passos, e o lote para no primeiro erro (`stopOnError` é `true` por padrão):

```
./macax '{"action":"batch","app":"Ajustes","steps":[
  {"action":"open_app"},
  {"action":"press","role":"AXButton","title":"Geral","exact":true},
  {"action":"wait_for","role":"AXButton","title":"Sobre"},
  {"action":"find","role":"AXStaticText","limit":100}
]}'
```

O código de saída é 0 se tudo deu certo, 1 se algo falhou e 2 se o JSON é inválido.

As ações que mudam alguma coisa (`press`, `type`, `key`, `click_at`, `menu` com `press:true`) seguem a mesma regra do `ui.sh`: só com o seu OK explícito na hora.

Detalhes de cada ação, como apontar para um elemento, exemplos e limites conhecidos estão em [`nativo/README.pt-BR.md`](nativo/README.pt-BR.md).


### Ilha Dinâmica, botão de pânico e log diário (novo)

A pasta [`ilha/`](ilha/README.pt-BR.md) traz a **Ilha Dinâmica**: uma pílula no topo da tela que só aparece quando um robô está agindo, mostrando o nome do robô e a ação atual. Ela tem um botão **Parar** e o atalho global **⌘⇧.**, que ligam o modo pânico: enquanto ele estiver ligado, o `macax` recusa qualquer ação até alguém retomar. Cada ação fica registrada num log local diário em `~/.mac-conector/logs/AAAA-MM-DD.jsonl`, sem texto digitado nem senhas.

O `macax` também ganhou o **`wait_for` inteligente**: espera um elemento aparecer ou sumir (`state: "disappear"`), conferindo a tela a cada ~130 ms e voltando assim que acontece, com `timeout_ms`. Funciona sozinho e dentro de `batch`, e para na hora se o pânico for acionado durante a espera.

## Segurança

- **Nunca coloque senhas, tokens ou chaves em arquivos** do projeto, prints ou chats. A senha fica só no Chaveiro.
- Ler a tela, abrir um painel dos Ajustes e listar botões é inofensivo. **Clicar, digitar, mudar configurações, usar `sudo` ou a senha só deve acontecer com o seu OK explícito na hora.** Combine essa regra com o seu agente.
- Prints e a saída do `ler.sh` podem mostrar dados pessoais (nomes, e-mails, redes, endereços). Revise antes de compartilhar.
- O uso é por sua conta e risco. Este software é oferecido como está, sem garantia; veja a [licença MIT](LICENSE).

## Licença

[MIT](LICENSE)
