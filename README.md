# Atualizações do AgentSolid e do 3D PRO

Programas de Afonso Henrique Mantovani. Este repositório guarda só os pacotes de instalação. O código-fonte fica em repositórios privados.

Para cada programa há uma pasta (`AgentSolid`, `3D-PRO`), com estes arquivos:

- o instalador `.exe` da versão mais nova e o da anterior, para quem baixa pelo site;
- o `.zip` da versão mais nova e o da anterior, para o botão Atualizar do programa;
- o `versao.json`, que diz qual é a versão, o nome do pacote e o SHA-256 dele.

O `versao.json` é assinado (RSA-SHA256). O programa instalado confere a assinatura com a chave pública que leva dentro (`Atualizar.ps1`). Ele recusa um pacote que:

- não tenha a assinatura certa;
- seja de outro programa;
- seja de uma versão igual ou mais antiga que a instalada;
- tenha um SHA-256 diferente do publicado.

Quem publica é o `Publicar.ps1`, chamado pelo `Empacotar.ps1` de cada programa. Ele precisa da chave privada, que nunca entra aqui.
