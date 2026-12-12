🇧🇷 [Versão em Português](README.pt-BR.md)

# mac-conector

Lightweight shell (zsh) and AppleScript scripts that sit on top of Grok Bot's native access to the Mac terminal. With them, Grok Bot can:

- **take a screenshot** (`print.sh`);
- **read information about the Mac** without changing anything: Wi-Fi, battery, storage, version, displays, sharing and Tailscale (`ler.sh`);
- **open System Settings panels** by name (`abrir-ajuste.sh`);
- **read the front window** (app, title, buttons and fields) and, with your OK, bring an app to the front, click or type using macOS Accessibility (`ui.sh`);
- **use a password stored in the macOS Keychain**, only when you ask, to type it into a field or into `sudo`, without writing the password to a file (`senha.sh`).

It installs nothing and doesn't use Homebrew or npm: only tools that already come with macOS.

## What you need

- macOS (the Settings panels were mapped on macOS 27; on earlier versions a panel may open somewhere else).
- The Grok Bot app installed and open on the Mac, which is how commands reach the terminal.

## macOS permissions

In **System Settings → Privacy & Security**:

1. **Screen & System Audio Recording** → turn on Grok Bot. Required for `print.sh`.
2. **Device Control and Data Access** → turn on Grok Bot. This is the permission formerly called Accessibility, required to read buttons, click and type (`ui.sh` and `senha.sh digitar`). If Grok Bot doesn't appear in the list, use the **+** button to add it.

Shortcuts to open these panels:

```
./abrir-ajuste.sh gravacao-tela
./abrir-ajuste.sh controle-dispositivo
```

After granting a permission, you may need to quit and reopen Grok Bot.

## How to install

```
git clone https://github.com/fabaor/mac-conector.git
cd mac-conector
chmod +x *.sh
```

You can put the folder anywhere. The scripts find their helper files (`ui.applescript` and `senha-digitar.js`) relative to their own folder, so they work from any directory.

## Usage

### `print.sh`

Takes a screenshot (silently), scales it down to at most 1400 px and saves it to `~/.grokbot-tmp/print.png`.

```
./print.sh
./print.sh ~/Desktop/print.png
```

### `ler.sh`

Only reads information, without changing anything.

```
./ler.sh lista
./ler.sh wifi
./ler.sh bateria
./ler.sh tudo
```

Topics: `wifi`, `bateria`, `armazenamento`, `versao`, `tela`, `compartilhamento`, `tailscale`, `tudo`.

The Wi-Fi network name may be hidden by macOS, even when connected. The `tailscale` topic shows the status of your Tailscale network (device names and addresses), so don't share that output publicly.

### `abrir-ajuste.sh`

Opens a System Settings panel by name.

```
./abrir-ajuste.sh lista
./abrir-ajuste.sh wifi
./abrir-ajuste.sh gravacao-tela
./abrir-ajuste.sh controle-dispositivo
```

Names: `wifi`, `bluetooth`, `rede`, `bateria`, `tela` (or `telas`), `som`, `notificacoes`, `privacidade`, `acessibilidade`, `gravacao-tela`, `controle-dispositivo`, `compartilhamento`, `geral`, `atualizacao`, `armazenamento`, `usuarios`, `teclado`, `mouse`, `trackpad`, `dock`, `aparencia`, `login` (or `itens-inicio`), `vpn`, `icloud`, `apple-id`.

Watch out for the three that are easy to mix up:

- `acessibilidade` opens the **Accessibility** panel (VoiceOver, zoom, etc.).
- `controle-dispositivo` opens **Device Control and Data Access**, under Privacy & Security.
- `gravacao-tela` opens **Screen & System Audio Recording**, in the same place.

The `mouse` panel only appears in Settings when a mouse is connected.

### `ui.sh`

Reads or uses the window that is in front.

```
./ui.sh janela
./ui.sh ativar "System Settings"
./ui.sh clicar "Geral"
./ui.sh digitar "texto"
```

`janela` lists the front app, the window title and the visible buttons and elements (the list is cut off at 200 items; password fields appear without their value). In System Settings, the sidebar items almost never expose their name; the script translates the identifier, so `Geral`, `Wi-Fi`, `Privacidade e Seguranca` etc. show up and can be clicked.

`ativar` brings an app to the front. Use it before clicking, so you don't hit another window.

### `senha.sh`

Uses a password that **you yourself** stored in the macOS Keychain and, only when you ask, types it into the front field or uses it with `sudo`.

First, store the password in Terminal. The Mac asks for the password, and it doesn't appear on screen or in the chat:

```
security add-generic-password -a "$USER" -s mac-conector-senha -w
```

Then:

```
./senha.sh digitar
./senha.sh digitar --enter
./senha.sh sudo <comando...>
```

`digitar` puts the password into the currently selected field. `--enter` presses Return at the end. `sudo` passes the password to an administrative command.

The password is never printed, written to a file or passed on the command line: it goes through stdin.

If you want a different Keychain item name, set these variables:

```
export MAC_CONECTOR_KEYCHAIN_ITEM="outro-nome"      # default: mac-conector-senha
export MAC_CONECTOR_KEYCHAIN_ACCOUNT="$USER"        # default: the current user
```

To change or remove the stored password:

```
security delete-generic-password -a "$USER" -s mac-conector-senha
```

macOS administrator dialogs sometimes reject automatic typing; in that case use this script's `sudo`, or type it yourself.

## Security

- **Never put passwords, tokens or keys in project files**, screenshots or chats. The password stays only in the Keychain.
- Reading the screen, opening a Settings panel and listing buttons is harmless. **Clicking, typing, changing settings, using `sudo` or the password should only happen with your explicit OK at that moment.** Agree on this rule with your agent.
- Screenshots and `ler.sh` output may show personal data (names, emails, networks, addresses). Review them before sharing.
- Use at your own risk. This software is provided as is, without warranty; see the [MIT license](LICENSE).

## License

[MIT](LICENSE)
