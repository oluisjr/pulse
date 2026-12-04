# Pulse 0.2 beta

[**Baixar Pulse para Windows (64 bits)**](https://github.com/oluisjr/pulse/releases/tag/v0.2.0-beta) · [Instruções de uso](LEIA-ME-PULSE.txt) · [Créditos](THIRD-PARTY-NOTICES.md)

> Versão experimental: o pacote ainda precisa ser testado no Windows com o mouse físico. O 3D usa conexão com o Sketchfab; se não abrir, o Pulse oferece configuração pela imagem 2D.

Aplicativo local para configurar o Logitech MX Master 3S no Windows 11, sem solicitar administrador. Adaptado do [Mouser 3.7.4](https://github.com/TomBadash/Mouser), revisão `7bd6737d872beeb4d21249edbc8e32960e5b0806`, de Tom Badash e colaboradores. A licença MIT original está em [LICENSE](LICENSE).

## Usar

Extraia a pasta completa e abra `Pulse.exe` com o MX Master 3S pareado por Bluetooth. O modelo online aparece quando o dispositivo é identificado como MX Master 3S. Em **Calibrar**, selecione um controle e depois clique no mesmo ponto do modelo; repita para pelo menos dois controles. Em seguida, clicar num ponto calibrado abre as ações rápidas. Se a internet, a rede corporativa ou o visualizador impedir o carregamento, **Usar 2D** mantém a configuração de botões e perfis disponível.

O visualizador 3D e o reconhecimento dos pontos são experimentais. Este beta foi verificado no Linux com um visualizador simulado; o modelo real não carregou no ambiente de teste e ainda não foi executado no Windows com hardware físico. O pacote Windows foi construído no Linux a partir do pacote oficial do Mouser e de wheels oficiais do PySide6, não em um Windows nativo. Verifique no notebook da empresa antes de depender dele.

O menu radial usa as ações já existentes do aplicativo. Os perfis mudam conforme o aplicativo em primeiro plano. Para manter os mapeamentos ativos, deixe o Pulse rodando na bandeja. Configurações e calibração ficam em `%APPDATA%\Pulse\config.json`; logs, em `%APPDATA%\Pulse\logs`. Inicialização com o Windows é opcional e desativada por padrão. O Pulse não possui atualizador automático.

O hook de mouse do Windows é global: enquanto o Logitech estiver conectado, alguns mapeamentos comuns podem também afetar outro mouse ou touchpad.

O programa não solicita privilégios de administrador. Janelas executadas com privilégio mais alto podem não aceitar comandos de um aplicativo comum, e a política corporativa pode impedir executáveis não assinados ou acesso ao Sketchfab. Isso não depende de vender ou distribuir o Pulse. Consulte a equipe de TI caso a política impeça seu uso.

## Modelo e licença

O modelo visualizado é [Logitech MX Master 3S, de Krystian](https://sketchfab.com/3d-models/logitech-mx-master-3s-e3f9cfe03c0e4aa79570cfd2402e65fd), mostrado pelo visualizador online do Sketchfab. O arquivo do modelo não é distribuído no Pulse. Este pacote destina-se ao uso pessoal solicitado; ele não pressupõe autorização para redistribuir a malha.

## Desenvolvimento

No Windows, `build-pulse.bat` usa Python e PyInstaller para criar `dist\Pulse\Pulse.exe`; distribua a pasta inteira. `Pulse.spec` inclui Qt WebEngine, além de QML e recursos necessários. O pacote experimental desta sessão foi montado com `tools/package_pulse_windows.py` usando o pacote original de Mouser 3.7.4 e wheels oficiais PySide6 6.12.0 para Windows x64. A ferramenta de montagem também usa o pacote Python `pefile` para substituir os recursos de ícone. Uma montagem e execução nativas no Windows continuam necessárias para validar o resultado.

A aplicação usa PySide6/Qt e Qt WebEngine; veja [Qt for Python](https://doc.qt.io/qtforpython-6/) e [licenciamento Qt](https://doc.qt.io/qt-6/licensing.html).
