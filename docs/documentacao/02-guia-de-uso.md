# 2. Guia de uso

Este guia explica como instalar e usar o EcoMap, primeiro como cidadão e depois como administrador.

## Instalação

### Android (celular)

1. No celular, abra o site **https://ecomap.educational-labs.com** e toque em baixar o app.
2. Abra o arquivo `ecomap.apk` baixado.
3. Se o Android avisar que o app vem de "fonte desconhecida", permita a instalação para o navegador. O EcoMap não está na Play Store.
4. Toque em **Instalar**.

### Windows (computador)

1. Baixe o arquivo `EcoMap-windows.zip` pelo link de download do projeto.
2. Clique com o botão direito no zip e escolha **Extrair tudo**. Não rode o app de dentro do zip.
3. Na pasta extraída, abra **`ecomap.exe`**.
4. Se o Windows mostrar "O Windows protegeu o computador", clique em **Mais informações** e depois em **Executar assim mesmo**. O aviso aparece porque o app não tem assinatura digital paga.

Requisitos: Windows 10 ou 11 de 64 bits. O mapa usa o Microsoft Edge WebView2, que já vem no Windows 10 e 11 atualizados. Se o app não abrir, instale o "Microsoft Visual C++ Redistributable (x64)" pelo site da Microsoft.

Para mudar o app de computador, copie a **pasta inteira**, não só o `ecomap.exe`.

## Conta

### Criar conta

1. Na tela inicial, toque em **Criar conta**.
2. Preencha nome, e-mail e senha. O telefone é opcional.
3. Aceite os termos de uso e a política de privacidade. Os dois podem ser lidos no próprio app.
4. O EcoMap envia um **código de 6 dígitos** para o seu e-mail. Digite o código no app para confirmar o e-mail.

### Entrar, senha esquecida e conta bloqueada

- **Entrar:** e-mail e senha.
- **Esqueceu sua senha?** Toque nesse link, digite o e-mail e use o código que chegar para criar uma senha nova.
- **Conta bloqueada:** depois de **5 senhas erradas**, a conta é bloqueada por segurança, em qualquer aparelho. Para desbloquear na hora, use **Desbloquear agora pelo e-mail** e digite o código recebido.

## Usar o app

O app tem três abas: **Mapa**, **Aprenda** e **Perfil**. Administradores têm também a aba **Admin**. No celular as abas ficam embaixo; no computador, na lateral.

### Mapa: onde descartar

1. Na aba **Mapa**, permita o uso da localização para o mapa começar onde você está. Sem permissão, use **Buscar por endereço** para escolher onde procurar.
2. Escolha o **tipo de lixo** que quer descartar, por exemplo "Eletrônicos e recarregáveis".
3. O mapa mostra os **pontos de coleta** que aceitam esse tipo, com marcadores na cor da categoria.
4. Toque num ponto para ver:
   - nome, endereço e telefone;
   - se está **aberto ou fechado** agora e o horário de fechamento;
   - os **tipos aceitos** e as condições. Por exemplo, "só embalagens vazias de cosméticos".
5. **Como chegar** traça a rota a pé, de bicicleta ou de carro. **Abrir no app de mapas** abre a rota no Google Maps (no app, se estiver instalado, ou no navegador).

Também dá para **buscar por endereço** e **ampliar a busca** quando não houver pontos por perto.

### Aprenda

Na aba **Aprenda** ficam os textos educativos sobre cada tipo de resíduo: como separar, por que separar e quais são os riscos. Dá para filtrar por tema e buscar por palavra.

### Sugerir um ponto de coleta

Conhece um local que recebe material reciclável e não está no mapa?

1. Toque em **Novo ponto**.
2. Siga os 3 passos: posição no mapa, dados do local (nome, endereço, telefone e site) e tipos de lixo aceitos.
3. Toque em **Enviar sugestão**.

A sugestão fica **pendente** até um administrador conferir. Em **Perfil → Minhas sugestões** você acompanha a situação; se ela for recusada, o motivo aparece lá. Cada pessoa pode enviar até 5 sugestões por dia.

### Perfil

| Opção | O que faz |
|---|---|
| **Editar meus dados** | Muda nome, telefone e e-mail. Para trocar o e-mail, o app pede a senha atual e envia um código para o e-mail novo |
| **Segurança** | Alterar senha, ver os **aparelhos conectados** (e desconectar algum) e ligar a **verificação em duas etapas** |
| **Minhas sugestões** | Situação dos pontos que você sugeriu |
| **Privacidade e dados** | O que o EcoMap guarda sobre você e os seus consentimentos |
| **Sair** | Sai da conta neste aparelho |
| **Excluir minha conta** | Apaga a conta, conforme a LGPD |

## Área administrativa

A aba **Admin** só aparece para quem tem um perfil administrativo. Cada seção aparece conforme as permissões do perfil.

### Primeiro acesso de administrador

1. O primeiro administrador é criado no servidor, com o comando `php artisan ecomap:admin` (veja a [parte 3](03-codigo-e-estrutura.md#administradores)).
2. Entre com o e-mail e a senha. Se a senha for provisória, o app pede uma nova na hora.
3. Configure a **verificação em duas etapas**, que é **obrigatória** para administradores. Use um aplicativo autenticador (Google Authenticator, Microsoft Authenticator ou a extensão "Authenticator" do navegador) e leia o QR code ou digite a chave mostrada.
4. **Guarde os códigos de recuperação** em lugar seguro. Eles salvam o acesso se você perder o autenticador.

Algumas ações sensíveis, como mudar permissões ou suspender usuários, pedem a senha de novo.

### Seções

| Seção | Para que serve |
|---|---|
| **Aprovações** | Fila de pontos sugeridos. Mostra o ponto no mapa e os pontos próximos, para evitar duplicidade. O administrador pode aprovar, com ou sem correções, recusar com um motivo e uma explicação ao cidadão, ou marcar como duplicado. Ninguém aprova a própria sugestão |
| **Pontos de coleta** | Cadastrar, editar, ativar e desativar pontos. A posição é escolhida no mapa ou por endereço |
| **Categorias de resíduos** | Nome, cor, ícone e orientações de cada tipo de lixo |
| **Conteúdos** | Textos da aba Aprenda (rascunho, publicado ou arquivado), com capa. Também dá para criar um conteúdo direto pela aba Aprenda, no botão **Novo conteúdo** |
| **Categorias de conteúdo** | Temas que organizam os conteúdos |
| **Usuários** | Listar, ver, suspender e reativar contas |
| **Administradores e perfis** | Dar ou tirar o perfil administrativo de alguém, desconectar aparelhos e editar as permissões de cada perfil |
| **Histórico de atividades** | Registro de tudo o que os administradores fizeram |
| **Configurações** | Ajustes gerais, como o limite de sugestões por dia e o raio de busca do mapa, e os textos legais |
| **Estatísticas** | Pontos por categoria e por cidade, sugestões e motivos de recusa |

### Dicas para manter os dados corretos

- Antes de aprovar, confira se o **pino está no lugar certo**. Na dúvida, ajuste no mapa.
- Escreva nas **condições** o que o local não aceita. Por exemplo, "não recebe copos descartáveis".
- Ao recusar, explique o motivo com educação: a pessoa recebe a explicação.
