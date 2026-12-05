# Pulse

[**Baixar Pulse para Windows 11**](https://github.com/oluisjr/pulse/releases/tag/v0.7.0-beta) · [Instruções](LEIA-ME-PULSE.txt) · [Créditos](THIRD-PARTY-NOTICES.md)

Pulse é um aplicativo local para configurar o Logitech MX Master 3S, com perfis por aplicativo, atalhos e configurações de DPI e SmartShift. O instalador é para o usuário atual e não solicita privilégios de administrador.

## Instalar

Na página da versão beta, baixe **Pulse-Setup-0.7.0-beta.exe**, abra o instalador e siga as instruções. Por padrão, ele instala em `%LOCALAPPDATA%\Programs\Pulse` e cria um atalho no menu Iniciar. Com o mouse pareado por Bluetooth, abra o Pulse e configure os controles. O ícone na bandeja oferece configurações rápidas e a opção de encerrar.

O programa é experimental e ainda precisa ser validado com o dispositivo físico e na rede corporativa. O visualizador 3D usa o Sketchfab e depende de conexão e das permissões da rede; use **Usar 2D** se ele não carregar. Clique no botão do mouse no modelo e, quando solicitado, identifique qual é. O Pulse salva o ponto e abre a escolha de ação. Identifique pelo menos dois controles para habilitar o reconhecimento por proximidade; use **Identificar** para corrigir um ponto.

Em **Geral**, escolha entre as seções Mouse, Aplicativo e Capturas. Ao selecionar um botão do mouse, use a busca para encontrar ações pelo nome ou categoria.

Ao atribuir **Menu radial** a um botão, um toque abre as ações; clique fora para fechá-lo. Na página **Menu radial**, personalize de quatro a oito esferas e adicione pastas com até nove ações, inclusive por perfil. Alterar a quantidade redistribui as posições; antes de remover uma posição preenchida, o Pulse pede confirmação. A pasta de captura oferece região, janela ativa e tela inteira; a captura acontece depois que o menu desaparece.

Em uma esfera ou pasta, escolha **Criar ação inteligente** para combinar até 16 etapas: ações, atalhos, esperas, abrir sites ou aplicativos e digitar texto. Essas sequências são locais e podem ser reutilizadas entre perfis. Há atalhos prontos para Teams, Zoom, Excel, Outlook e navegador; o aplicativo correspondente precisa estar em foco. Plugins proprietários do Options+ não são instalados ou importados pelo Pulse.

A navegação inferior flutua sobre o conteúdo, com desfoque de vidro quando a renderização gráfica oferece suporte; em renderização por software, uma camada translúcida mantém os controles legíveis.

O Windows pode bloquear aplicativos não assinados e as regras da empresa podem restringir conexões ou instalações. O Pulse não solicita elevação e não contorna essas políticas. Aplicativos elevados podem não receber comandos do Pulse. O hook de mouse do Windows é global: alguns mapeamentos podem afetar outros mouses ou o touchpad.

Configurações e logs ficam em `%APPDATA%\Pulse`. O início automático é opcional e desativado por padrão.

## Modelo e créditos

O modelo é [Logitech MX Master 3S, de Krystian](https://sketchfab.com/3d-models/logitech-mx-master-3s-e3f9cfe03c0e4aa79570cfd2402e65fd), exibido pelo visualizador online do Sketchfab. O arquivo 3D não é distribuído no Pulse. O Pulse é uma adaptação do [Mouser](https://github.com/TomBadash/Mouser), de Tom Badash e colaboradores, sob licença MIT; veja [LICENSE](LICENSE) e [créditos de terceiros](THIRD-PARTY-NOTICES.md).

## Desenvolvimento

No Windows, `build-pulse.bat` usa Python e PyInstaller para criar `dist\Pulse\Pulse.exe`. `packaging\windows\Pulse.iss` cria um instalador para o usuário atual com Inno Setup 6. O build usa os hooks do PyInstaller para incluir o Qt WebEngine e seus recursos.
