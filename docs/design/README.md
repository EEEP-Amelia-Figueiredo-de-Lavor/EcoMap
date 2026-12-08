# EcoMap — Design do aplicativo

Design oficial do app, feito no Canva. Este documento traduz as telas em regras de implementação para o Flutter. O EcoMap **não tem painel web**: cidadãos e administradores usam o mesmo app, e a administração fica numa área própria, acessada pelo Perfil (seção 8).

## Arquivos

| Arquivo | Conteúdo |
|---|---|
| `ecomap-telas-app.pdf` | Exportação original do Canva (6 telas) |
| `telas/01-login.png` | Login |
| `telas/02-inicio-mapa.png` | Início: mapa com a localização do usuário |
| `telas/03-escolha-do-lixo.png` | Escolha da categoria de resíduo |
| `telas/04-pontos-de-coleta.png` | Mapa com os pontos de coleta da categoria |
| `telas/05-detalhes-do-ponto.png` | Painel com os dados do ponto selecionado |
| `telas/06-tipos-aceitos.png` | O que o ponto aceita |
| `assets/logo.png` | Logo oficial (1080×1080 px, PNG com cantos transparentes) |
| `assets/fundo-folhas.png` | Ilustração de folhas do fundo do login |
| `assets/icone-vidro.png` | Ícone da categoria Vidro (traço branco) |

Os nomes de lugares, endereços e telefones que aparecem nas telas (Iguatu, Assaí Atacadista etc.) vêm de capturas do Google Maps usadas como ilustração. **Não são dados do EcoMap** e não devem ser usados no app nem nos seeders.

---

## 1. Fluxo principal

```
Login ──> Início ──[DESCARTAR AGORA]──> Escolha seu lixo ──[categoria]──> Pontos de coleta
                                                                              │ toque no marcador
                                                                              v
                                    Tipos aceitos <──[TIPOS]── Detalhes do ponto (painel inferior)
```

| Tela | Elementos | Comportamento |
|---|---|---|
| **Login** | Cabeçalho (logo + "EcoMap"), título "Faça seu login:", campo "Digite seu E-mail ou CPF:", campo de senha, "Esqueceu sua senha? Redefinir senha", botão ENTRAR, "Não possui uma conta?" + botão CRIE SUA CONTA, rodapé de créditos, fundo de folhas | Rodapé: "© Pensado, desenhado e desenvolvido por 3º informática 2026". Administradores entram pela mesma tela; o código do 2FA é pedido em seguida (seção 8.1). |
| **Início** | Logo + título "Você está aqui:", mapa em moldura arredondada centrado na localização do usuário, botão DESCARTAR AGORA sobre o mapa, avatar do perfil (canto inferior esquerdo), "Olá, {nome}!" e "Saiba onde descartar seu lixo corretamente!" | Avatar abre o Perfil |
| **Escolha seu lixo** | Título "Escolha seu lixo", mapa esmaecido ao fundo, painel com a lista de categorias (círculo colorido com ícone + nome em caixa alta), botão DESCARTAR AGORA | Uma categoria por vez; ao tocar, abre Pontos de coleta filtrado |
| **Pontos de coleta** | Título "PONTOS DE COLETA", botão fechar (X vermelho), mapa com marcadores na **cor da categoria escolhida**, indicador da categoria (círculo com cor e ícone, canto inferior esquerdo) | X volta para a escolha da categoria; marcadores carregam conforme a área visível do mapa |
| **Detalhes do ponto** | O mapa sobe e um painel inferior mostra: nome em caixa alta, endereço, "Aberto · Fecha 22:00" (calculado dos horários), site, telefone e botão TIPOS | Telefone abre o discador; site abre o navegador; endereço pode abrir rotas no app de mapas |
| **Tipos aceitos** | Cabeçalho com X, nome do ponto, campo de busca, texto sobre o que o local aceita | Conteúdo vem das categorias aceitas pelo ponto, com suas condições, e da descrição do ponto. A busca filtra essa lista localmente. |

---

## 2. Cores

Centralize todas em `lib/core/theme/` (ex.: `AppColors`). Nenhuma cor fixa nas telas.

### 2.1 Interface

| Token | Hex | Uso |
|---|---|---|
| `background` | `#E1FFC9` | Fundo das telas |
| `surface` | `#F4FFEB` | Cabeçalho e rodapé do login, painel da lista de categorias |
| `primary` | `#005909` | Botões principais, moldura do mapa |
| `onPrimary` | `#E1FFC9` | Texto dos botões principais |
| `link` | `#099F13` | Links ("Redefinir senha") e o status "Aberto" |
| `textPrimary` | `#000000` | Títulos, rótulos e bordas de botões e campos |
| `textBody` | `#191919` | Textos corridos e dados do ponto |
| `iconMuted` | `#4B4B4B` | Ícone da busca e ícones secundários |
| `close` | `#FF0000` | Botão fechar (X) e ações destrutivas |
| `markerCenter` | `#FFCE93` | Centro do marcador no mapa |
| `card` | `#FFFFFF` | Painel de detalhes, campos de texto |
| `secondaryAction` | `#6CC823` | Botão TIPOS |

### 2.2 Categorias de resíduos

Seguem o padrão de cores da coleta seletiva da Resolução CONAMA nº 275/2001. Cada categoria guarda sua cor em `waste_categories.color_hex`; o app usa esse valor no círculo da lista, no indicador e nos marcadores.

| Categoria (nome no app) | `slug` | `color_hex` | `icon_key` |
|---|---|---|---|
| Papel | `papel` | `#0596FF` | `paper` |
| Metal | `metal` | `#FFD600` | `metal` |
| Vidro | `vidro` | `#6CC823` | `glass` |
| Plástico e derivados | `plastico-e-derivados` | `#FF0000` | `plastic` |
| Eletrônicos e recarregáveis | `eletronicos-e-recarregaveis` | `#FF8A00` | `electronics` |
| Matéria orgânica | `materia-organica` | `#5B2C00` | `organic` |
| Madeira | `madeira` | `#000000` | `wood` |
| Medicamentos vencidos e embalagens | `medicamentos-vencidos` | `#C2185B` | `medicine` |

Ícones: traço branco dentro do círculo colorido. Só o ícone de Vidro foi exportado como imagem (`assets/icone-vidro.png`); os demais são vetores do Canva. Exporte-os em SVG do Canva ou use o ícone equivalente do Phosphor Icons (seção 6), mapeado pelo `icon_key`.

---

## 3. Tipografia

| Fonte | Uso |
|---|---|
| **Lilita One** | Títulos de tela, botões, nomes de categorias, X do botão fechar |
| **Roboto Regular** | Rótulos de campos, textos, saudação, dados do ponto |

As duas são Google Fonts. Inclua os arquivos `.ttf` em `mobile/assets/fonts/`, para funcionar offline, em vez de baixar em tempo de execução.

Tamanhos: o Canva usa uma tela de 810 pt de largura. Para um celular de referência com 360 dp de largura, multiplique por **0,44**:

| Elemento | Canva (pt) | App (sp) |
|---|---|---|
| Título do login ("Faça seu login:") | 100 | 44 |
| Título de tela ("Você está aqui:", "Escolha seu lixo") | 77 | 34 |
| Título "PONTOS DE COLETA" | 57 | 25 |
| Botão principal | 47 | 21 |
| Nome de categoria na lista | 44 | 20 |
| Nome do ponto no painel | 47 | 21 |
| Rótulos e textos | 32–33 | 14–15 |
| Saudação, créditos | 28 | 12–13 |

Use os valores como referência e ajuste com bom senso para telas menores; títulos não devem quebrar em mais de duas linhas.

---

## 4. Componentes

| Componente | Especificação |
|---|---|
| **Botão principal** | Formato pílula (raio total), fundo `primary`, borda `textPrimary` de ~2 dp, texto em Lilita One caixa alta na cor `onPrimary`. Ex.: ENTRAR, DESCARTAR AGORA, CRIE SUA CONTA. |
| **Campo de texto** | Formato pílula, fundo `card`, borda `textPrimary` de ~2 dp, rótulo acima do campo em Roboto ("Digite sua senha:"). Campo de senha com opção de mostrar/ocultar. |
| **Moldura do mapa** | Cantos bem arredondados (~32 dp), borda `primary` de ~2 dp. O botão principal fica sobreposto à parte inferior. |
| **Lista de categorias** | Painel `surface` semitransparente sobre o mapa. Cada item: círculo de ~48 dp na cor da categoria com ícone branco + nome em Lilita One caixa alta. Área de toque na linha inteira. |
| **Botão fechar** | Círculo `close` de ~40 dp com "X" branco em Lilita One, no canto superior direito. |
| **Indicador de categoria** | Círculo de ~56 dp com a cor e o ícone da categoria escolhida, no canto inferior esquerdo do mapa. |
| **Marcador do mapa** | Pino na cor da categoria escolhida com centro `markerCenter` (bitmap personalizado no `google_maps_flutter`). |
| **Painel de detalhes** | Fundo `card`, nome do ponto em Roboto caixa alta com divisória abaixo, linhas com ícone + texto (endereço, horário, site, telefone). Ícones na cor `primary`. Botão circular TIPOS (`secondaryAction`, texto branco em Lilita One + ícone de lixeira) à direita. |
| **Cabeçalho** | Logo (`assets/logo.png`) à esquerda e título da tela ao lado, sobre `background`. |
| **Avatar do perfil** | Círculo de ~56 dp no canto inferior esquerdo da tela Início, com a inicial do nome enquanto não houver foto. |

**Windows (janelas largas):** o app também é gerado para Windows (EXE). A interface é a mesma do celular; a janela abre com cerca de 480 × 900 e pode ser redimensionada. Em larguras acima de 600 dp, o conteúdo das telas de formulário e de lista fica centralizado com largura máxima de 560 dp, e as telas de mapa ocupam a janela toda. Na área administrativa, a partir de 1000 dp, a revisão de aprovação mostra mapa e dados lado a lado, com a barra de ações no rodapé.

---

## 5. Pendências do design

| Item | Situação | Encaminhamento |
|---|---|---|
| Nome do app | **Definido: EcoMap.** O "NOME DO RPOJETO" do design é espaço reservado | Usar "EcoMap" no cabeçalho e em todo o app |
| Logo | **Definida:** `assets/logo.png`, usada como está. As regras contra visual de IA (seção 6) valem para as telas, não para a logo. | Usar no cabeçalho das telas (no lugar do quadrado "LOGO") e como ícone do app, gerado com `flutter_launcher_icons` (fundo adaptativo do Android na cor creme da logo, `#FBF8EF`) |
| Login por "E-mail ou CPF" | **Definido: mantido.** CPF opcional no cadastro, guardado criptografado | Um único campo aceita e-mail ou CPF; o app detecta pelo formato (11 dígitos = CPF, com ou sem máscara) |
| Campo de busca em "Tipos aceitos" | **Definido:** filtra a lista do que aquele ponto aceita | Filtro local, sem chamada à API |
| Telas sem design | Cadastro, verificação de e-mail, redefinir senha, perfil, segurança, privacidade, excluir conta, guia da categoria, conteúdos educativos, sugerir ponto, minhas sugestões e toda a área administrativa | Criadas pela equipe com o Claude, conforme as seções 6 a 8 |
| Estados sem design | Carregando, vazio, erro de conexão, localização negada, ponto sem horário informado | Seção 7.13 |

---

## 6. Telas novas

As telas e estados que faltam são criados a partir das 6 telas existentes, para parecerem parte do mesmo app, e com as skills de design disponíveis na sessão do Claude (por exemplo: direção visual, revisão de acabamento, revisão de UX, revisão de textos, checagem de ícones e imagens). O objetivo é um app com identidade própria, sem a aparência genérica de interface gerada por IA. Vale também para a área administrativa.

**Partir do que já existe:**
- Usar só os tokens das seções 2 a 4: cores, fontes, tamanhos e componentes. Cor ou componente novo só se nenhum existente servir, e então registrado neste documento.
- Repetir os padrões das telas atuais: cabeçalho com logo + título em Lilita One, fundo `background`, botões em pílula com borda preta, campos em pílula com rótulo acima.
- Reaproveitar a ilustração de folhas e a linguagem visual das categorias (círculos coloridos com ícone de traço branco).

**Evitar o visual genérico de IA:**
- Nada de gradientes decorativos, efeito de vidro (glassmorphism), sombras exageradas ou cartões flutuando sem motivo.
- Nada das cores e componentes padrão do Material sem ajuste ao tema (roxo padrão, botões retangulares, AppBar padrão).
- **Emojis nunca.** Onde caberia um emoji, use um ícone. Os ícones vêm de uma única família, **Phosphor Icons** (pacote `phosphor_flutter`), no estilo de traço, que combina com os ícones de categoria. Nada de misturar com os ícones padrão do Material nem de usar ícones genéricos de outros conjuntos. Ícone que não existir no Phosphor é desenhado no mesmo traço e guardado em SVG em `mobile/assets/icons/`.
- Nada de texto de preenchimento ("Lorem ipsum", "Texto aqui"): textos reais, em português, curtos e no tom das telas existentes ("Saiba onde descartar seu lixo corretamente!").
- Nada de grades de cartões iguais para tudo: cada tela organizada pela tarefa que o usuário faz nela.

**Antes de considerar uma tela pronta:**
- Comparar lado a lado com as telas de `telas/`: precisa parecer do mesmo app.
- Conferir os estados (carregando, vazio, erro), o toque em telas pequenas (área mínima de 48 dp) e o contraste do texto.
- Registrar a tela nova neste documento (seção 1) com uma captura em `telas/`.

---

## 7. Telas novas do aplicativo

Descrição de cada tela que falta: o que ela tem, como se comporta e o que evitar. Textos entre aspas são os textos sugeridos para a interface.

### 7.1 Navegação

> **Atualizado (versão B):** a regra original era não ter barra de navegação inferior. A versão B, escolhida pela equipe, tem **barra inferior no celular** (Mapa, Aprenda, Perfil e, para administradores, Admin) e **barra lateral no PC**. O "Novo ponto" fica em destaque no início, e a tela de pontos traça rotas até o ponto. A tabela abaixo continua valendo para os atalhos dentro das telas.

Texto original: o design não tem barra de navegação inferior; o app é guiado pela tarefa principal (descartar). Os acessos novos ficam em pontos que já existem:

| A partir de | Elemento | Leva a |
|---|---|---|
| Início | Avatar do perfil (já existe) | Perfil |
| Início | Link "Aprenda a descartar →" abaixo da saudação, em Roboto na cor `link` | Conteúdos educativos |
| Início | Faixa discreta "3 pontos aguardando aprovação" acima da saudação, **só para administradores com pendências** | Aprovações |
| Pontos de coleta | Indicador da categoria (já existe), ao ser tocado | Guia da categoria |
| Pontos de coleta | Botão em pílula secundário "Não achou? Sugira um ponto", no rodapé do mapa | Sugerir ponto |
| Perfil | Item "Minhas sugestões" | Minhas sugestões |
| Perfil | Item "Área administrativa", **só para quem tem perfil administrativo** | Área administrativa (seção 8) |

### 7.2 Cadastro ("Crie sua conta")

- Mesma estrutura do login: cabeçalho, fundo de folhas, título "Crie sua conta:" em Lilita One.
- Campos em pílula, com rótulo acima: "Seu nome:", "Seu e-mail:", "Seu CPF (opcional):" com máscara `000.000.000-00`, "Crie uma senha:", "Repita a senha:".
- Abaixo da senha, os requisitos aparecem como lista que vai sendo marcada enquanto a pessoa digita ("8 caracteres ou mais", "letras e números"), em vez de um medidor colorido genérico.
- Dois checkboxes obrigatórios, cada um com link que abre o texto no próprio app: "Li e aceito os Termos de uso" e "Li e aceito a Política de privacidade". Um terceiro, desmarcado por padrão: "Quero receber novidades do EcoMap".
- Botão CRIAR CONTA; abaixo, "Já tem uma conta? Entrar".
- Erros do servidor aparecem embaixo do campo correspondente, em texto, sem pop-up.

### 7.3 Verificação de e-mail

- Logo após o cadastro, sobre o fundo de folhas: título "Confira seu e-mail", texto "Enviamos um código de 6 dígitos para fulano@email.com."
- Campo do código: 6 casas separadas, com teclado numérico, foco automático e colagem do código inteiro.
- Botão CONFIRMAR. Código errado: "Código incorreto. Você tem mais 4 tentativas." Código expirado: "Este código expirou. Peça um novo."
- "Reenviar código", desativado por 60 segundos com contagem ("Reenviar em 42 s"), e "Usar outro e-mail".
- Sem a verificação, o app funciona para consulta, mas sugerir pontos pede a confirmação.

### 7.4 Redefinir senha

Tudo no app, sem página web:

1. "Redefinir senha": campo "Seu e-mail ou CPF:", botão ENVIAR CÓDIGO. Depois do envio, sempre a mesma mensagem: "Se existir uma conta com esses dados, enviamos um código para o e-mail cadastrado."
2. Campo do código de 6 dígitos (mesmo componente da verificação de e-mail).
3. "Crie uma nova senha:" e "Repita a senha:", com os requisitos visíveis. Botão SALVAR SENHA.
4. Volta ao login com "Senha alterada. Entre com a nova senha." Todos os aparelhos conectados são desconectados.

### 7.5 Perfil

- Cabeçalho com logo e título "Meu perfil".
- Bloco do usuário: avatar grande com a inicial, nome em Lilita One, e-mail e CPF mascarado (`***.456.789-**`) em Roboto. Para administradores, abaixo do nome, o perfil em texto ("Moderador").
- Lista de opções em linhas simples, cada uma com ícone de traço à esquerda e seta à direita:
  - "Editar meus dados"
  - "Segurança" (senha, aparelhos conectados e verificação em duas etapas)
  - "Minhas sugestões"
  - "Privacidade e dados"
  - "Área administrativa" (só para administradores, separada das demais por uma divisória e com ícone de escudo)
  - "Sair"
- Separado no fim, em texto vermelho, sem botão chamativo: "Excluir minha conta".
- Se `must_change_password` estiver ativo, o app abre direto a troca de senha, sem acesso ao restante até concluí-la.

### 7.6 Segurança

- **Alterar senha:** "Senha atual:", "Nova senha:", "Repita a nova senha:", com os requisitos visíveis (8 caracteres para cidadãos, 12 para administradores). Ao salvar: "Senha alterada. Os outros aparelhos foram desconectados."
- **Aparelhos conectados:** lista com nome do aparelho e "último uso há 2 dias"; o aparelho atual marcado como "Este aparelho". Cada um com "Desconectar"; no fim, "Desconectar todos os outros".
- **Verificação em duas etapas:**
  - Cidadão: opcional, com interruptor "Ativar".
  - Administrador: obrigatória; mostra "Ativada" sem opção de desligar, com "Gerar novos códigos de recuperação" (pede a senha).
  - Configuração: passo 1, "Instale um aplicativo autenticador" (com exemplos); passo 2, botão "Copiar chave" e QR code (para configurar em outro aparelho); passo 3, campo para o primeiro código; passo 4, exibição dos códigos de recuperação **uma única vez**, com "Copiar códigos" e a confirmação "Guardei meus códigos" para continuar.

### 7.7 Privacidade e dados

- "O que o EcoMap guarda sobre você": nome, e-mail, CPF (mascarado), telefone, data de cadastro, número de sugestões enviadas.
- Consentimentos com interruptor: "Receber novidades por e-mail". Termos de uso e política de privacidade aparecem como aceitos, com data e versão, e links para lê-los no app.
- Texto curto: "Sua localização é usada só para mostrar os pontos perto de você e não fica guardada."

### 7.8 Excluir conta

- Título "Excluir sua conta", texto direto do que acontece: "Seus dados pessoais serão apagados. Os pontos que você sugeriu e já foram aprovados continuam no mapa, sem o seu nome. Sugestões em avaliação serão canceladas. Essa ação não pode ser desfeita."
- Campo "Digite sua senha para confirmar:" e botão EXCLUIR CONTA em `close` (vermelho), com o botão "Cancelar" em destaque maior, na cor `primary`.
- Depois: volta ao login com a mensagem "Sua conta foi excluída."

### 7.9 Guia da categoria

- Painel que sobe da parte inferior ao tocar no indicador da categoria em Pontos de coleta.
- Topo com o círculo da categoria e o nome em Lilita One ("PAPEL").
- Duas seções: "Como descartar" (`disposal_guidance`) e "Por que isso importa" (`health_risk_notes`, riscos à saúde e ao meio ambiente). Texto em parágrafos curtos.
- Link "Ver conteúdos sobre papel →" para os conteúdos educativos filtrados.

### 7.10 Conteúdos educativos ("Aprenda")

- Cabeçalho com logo e título "Aprenda".
- Campo de busca em pílula, igual ao da tela Tipos aceitos.
- Filtro por categoria de conteúdo em pílulas roláveis na horizontal: borda preta; a selecionada com fundo `primary` e texto `onPrimary`.
- Lista em linhas, não em grade de cartões: título em Lilita One, resumo em Roboto (até 2 linhas), "4 min de leitura" em `iconMuted`, divisória fina entre itens. Sem fotos de banco de imagens.
- Leitura: título grande em Lilita One, categoria e tempo de leitura, corpo em Roboto com espaçamento confortável (16 sp, entrelinha 1,5), e no fim "Fonte:" com a referência.
- Vazio: "Nenhum conteúdo encontrado para 'pilha'. Tente outra palavra."

### 7.11 Sugerir ponto

Fluxo em 3 passos na mesma tela, com indicador "Passo 1 de 3" em texto (não em barra de progresso genérica):

1. **Onde fica:** mapa na moldura arredondada com um pino fixo no centro; o usuário arrasta o mapa até o local ("Arraste o mapa até o local do ponto"). O endereço aparece abaixo, preenchido automaticamente pelo backend (geocodificação reversa), e pode ser corrigido. Botão CONTINUAR.
2. **O que aceita:** "Nome do local:", "Tipo de local:" (lista), e as categorias aceitas usando os mesmos círculos coloridos da tela Escolha seu lixo, agora como seleção múltipla (selecionado = círculo com borda `primary` grossa e marca de seleção). Campo opcional "Alguma condição? (ex.: só pilhas pequenas)".
3. **Horário e contato (opcional):** dias da semana em pílulas; para cada dia marcado, horário de abertura e fechamento, com "Adicionar outro horário" para turno duplo. Opção "Não sei o horário". Telefone e site opcionais. Botão ENVIAR SUGESTÃO.

- Após o envio: tela de confirmação sobre o fundo de folhas: "Sugestão enviada! Nossa equipe vai conferir as informações antes de o ponto aparecer no mapa. Você acompanha em Minhas sugestões."
- Limite diário atingido: "Você já enviou o máximo de sugestões por hoje. Tente amanhã."
- E-mail não confirmado: a tela explica e leva à verificação de e-mail.

### 7.12 Minhas sugestões

- Lista em linhas: nome do ponto em Lilita One, endereço resumido e data em Roboto, e a situação com ícone + texto (nunca só cor):
  - "Em avaliação" (ícone de relógio, `iconMuted`)
  - "Aprovado — já está no mapa" (ícone de confirmação, `link`)
  - "Não aprovado" (ícone X, `close`), com o motivo logo abaixo, ex.: "Este local já está no mapa."
- Tocar num ponto aprovado abre o mapa nele; num não aprovado, mostra os dados enviados e o motivo completo.
- Vazio: "Você ainda não sugeriu nenhum ponto. Conhece um local de descarte que não está no mapa?" + botão SUGERIR UM PONTO.

### 7.13 Estados

| Estado | Como aparece |
|---|---|
| Carregando o mapa | Indicador circular na cor `primary` + texto "Buscando pontos perto de você…" sobre o mapa. Sem esqueletos animados genéricos. |
| Nenhum ponto na área | Faixa sobre o mapa: "Nenhum ponto para PAPEL nesta área." + pílulas "Ampliar busca" e "Sugerir um ponto". |
| Sem conexão | Ilustração de folhas + "Sem conexão com a internet. Confira sua rede e tente de novo." + botão TENTAR DE NOVO. |
| Erro do servidor | "Algo deu errado do nosso lado. Tente de novo em instantes." Sem códigos técnicos para o usuário. |
| Localização negada | "Sem acesso à sua localização, não dá para mostrar os pontos perto de você." + botões PERMITIR LOCALIZAÇÃO e "Buscar por endereço". |
| Ponto sem horário | "Horário não informado" no lugar de "Aberto · Fecha 22:00". |
| Sessão expirada | Volta ao login com "Sua sessão expirou. Entre de novo." |
| Sem permissão | "Você não tem permissão para esta ação." (área administrativa, quando o perfil não permite) |

---

## 8. Área administrativa (dentro do app)

Mesmo app, mesmo visual, adaptado a tarefas de gestão no celular. Só aparece para quem tem perfil administrativo, e cada item só aparece se o perfil tiver a permissão correspondente.

### 8.1 Entrada e segurança

- **Login:** mesma tela de login. Para administradores, depois da senha vem a tela "Código de verificação": "Digite o código de 6 dígitos do seu aplicativo autenticador." (componente de 6 casas), com o link "Usar um código de recuperação".
- **Primeiro acesso após receber um perfil:** o app exige, em sequência, a troca de senha (mínimo de 12 caracteres) e a configuração da verificação em duas etapas (seção 7.6). Sem isso, a área administrativa não abre.
- **Sessão do administrador:** expira após 30 minutos sem uso e, em qualquer caso, após 8 horas. Ao expirar: "Por segurança, sua sessão de administrador expirou. Entre de novo."
- **Ações sensíveis** pedem a senha num painel inferior ("Confirme sua senha para continuar"): dar ou remover perfil, suspender usuário, alterar permissões, alterar configurações.
- **Bloqueio:** após 5 tentativas erradas de senha ou código: "Acesso bloqueado por 15 minutos por excesso de tentativas."

### 8.2 Início da área administrativa

- Cabeçalho com logo e título "Administração".
- Indicadores no topo, em linha rolável: **"Aguardando aprovação"** (destacado em `primary`, toque leva às Aprovações), usuários cadastrados, pontos ativos, conteúdos publicados.
- Lista de seções em linhas com ícone e seta (mesmo padrão do Perfil): Aprovações (com o número de pendentes), Pontos de coleta, Categorias de resíduos, Conteúdos, Categorias de conteúdo, Usuários, Administradores e perfis, Histórico de atividades, Configurações, Estatísticas.

### 8.3 Aprovações (tela de aprovação de pontos)

**Lista:**
- Abas em pílula: "Pendentes", "Aprovadas", "Recusadas".
- Pendentes em ordem de chegada, **mais antigas no topo**, para nenhuma ficar esquecida.
- Cada linha: nome sugerido em Lilita One, círculos pequenos das categorias, bairro e cidade, "enviado há 3 dias", e o selo **"Possível duplicado"** (ícone de alerta + texto) quando houver ponto ativo a até 100 m.
- Filtro (ícone de funil no cabeçalho, abre painel inferior): cidade, categoria, período, só possíveis duplicados.

**Revisão de uma sugestão:**
- **Topo — mapa** (metade da altura da tela, moldura arredondada): o ponto sugerido em destaque com pino arrastável, para corrigir a posição, e os pontos já cadastrados num raio de 200 m em cinza.
- **"Pontos próximos"** logo abaixo do mapa: nome, distância ("a 35 m") e categorias de cada ponto existente, com o botão "É este".
- **Dados da sugestão**, em seções recolhíveis e editáveis: Local (nome, tipo), Endereço, Categorias aceitas (círculos com seleção múltipla e condições), Horários (com turno duplo), Contato. Campo alterado pelo administrador ganha a etiqueta "Corrigido"; tocar na etiqueta mostra o valor original enviado.
- **Quem sugeriu:** nome, e-mail mascarado (`fu***@gmail.com`), membro desde, e histórico ("12 sugestões: 10 aprovadas, 2 recusadas"). Sem CPF.
- **Histórico** da sugestão (criação e avaliações anteriores).
- **Barra fixa no rodapé** com dois botões lado a lado:
  - **Recusar** (borda e texto `close`): abre um painel inferior com o motivo obrigatório ("Local duplicado", "Local não encontrado", "Não aceita os resíduos informados", "Informações insuficientes", "Outro") e o campo "Explicação para o cidadão" (obrigatório, pré-preenchido conforme o motivo e editável). O cidadão vê essa explicação em Minhas sugestões.
  - **APROVAR** (`primary`): salva as correções e publica o ponto. Com campos corrigidos, o texto muda para "APROVAR COM CORREÇÕES".
- **"É este"** num ponto próximo: recusa como duplicado, vinculando o ponto existente, com a explicação "Este local já está no mapa."
- Depois de qualquer ação: mensagem curta de confirmação e abertura da **próxima pendente** ("Próxima: Mercado X, enviada há 3 dias"), ou "Nenhuma sugestão pendente. Bom trabalho!" quando a fila acabar.

**Regras:**
- Exige a permissão `collection_points.review`.
- Concorrência: se outro administrador avaliou a mesma sugestão enquanto a tela estava aberta, a ação é bloqueada com "Esta sugestão já foi avaliada por Fulano às 14:32", e a tela recarrega.
- Toda ação grava `collection_point_reviews` e `admin_activity_logs`.

### 8.4 Demais telas da área administrativa

Todas seguem o mesmo padrão: lista em linhas com busca em pílula e filtro em painel inferior; botão "Novo" no cabeçalho; formulário em seções recolhíveis; ações destrutivas com confirmação.

| Tela | Conteúdo |
|---|---|
| Pontos de coleta | Lista com filtros (status, categoria, cidade, tipo); formulário com mapa para posicionar o pino (arrastando o mapa ou buscando o endereço), categorias com condições, horários com turno duplo; ativar/desativar com confirmação. |
| Categorias de resíduos | Lista com a ordem de exibição (arrastar para reordenar); formulário com nome, cor (com prévia do círculo e do marcador), ícone, orientação de descarte e riscos à saúde. Categoria com pontos vinculados só pode ser desativada. |
| Conteúdos | Lista com status (Rascunho, Publicado, Arquivado); editor de texto em Markdown com abas "Escrever" e "Visualizar"; campo de fonte obrigatório para publicar. |
| Categorias de conteúdo | Lista simples com nome, ordem e ativo/inativo. |
| Usuários | Lista com e-mail e CPF mascarados; detalhe com dados, consentimentos e sugestões; suspender/reativar com motivo (pede a senha do administrador). |
| Administradores e perfis | Administradores: lista; "Dar perfil a um usuário" (busca por e-mail de um usuário existente com e-mail verificado → escolha do perfil → confirmação com senha); remover perfil; desconectar todos os aparelhos de um administrador. Perfis: lista; permissões por grupo com interruptores; perfis do sistema protegidos. |
| Histórico de atividades | Lista somente leitura com filtros por administrador, ação, entidade e período; detalhe mostra o antes e depois das alterações. |
| Configurações | Grupos: limite diário de sugestões, raio padrão do mapa, prazos de retenção, textos legais (Termos de uso e Política de privacidade, com versão). Alterações pedem a senha e ficam no histórico. |
| Estatísticas | Pontos ativos por categoria (barras horizontais com a cor de cada categoria) e por cidade; sugestões dos últimos 30 dias (recebidas, aprovadas, recusadas) e motivos de recusa mais comuns. |
