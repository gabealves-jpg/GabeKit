# GabeKit

Componentes SwiftUI reutilizáveis entre os apps do Gabe, no iPhone, no iPad e
no Mac (iOS 26, macOS 26). Cada componente é um produto do pacote; o app
importa só o que usa.

| Produto | O que é | Usado em |
| --- | --- | --- |
| `LiquidGlassPicker` | Seletor em cápsula de Liquid Glass com a opção escolhida no centro (nasceu no seletor de meses do Cashola) | Cashola, Pagr, Resonance |

## LiquidGlassPicker: escolher o modo

O `mode:` é obrigatório. Escolha pelo tipo de lista, não pela aparência:

| Lista | Modo | Exemplos |
| --- | --- | --- |
| Fechada e curta (2–4 opções que cabem na largura) | `.fixed` | Semana / Mês / Ano; Entradas / Saídas |
| Sequência contínua, só a vizinhança importa | `.scrolling` | Mês anterior / atual / seguinte |
| Aberta, variável ou criada pelo usuário | `.scrollable` | Filtros da Biblioteca do Pagr |

- `.fixed` divide a cápsula em partes iguais e o chip desliza até a opção
  tocada. Nada sai pelas bordas.
- `.scrolling` mantém a escolhida no centro. Passe só a janela em volta dela
  e recalcule a cada escolha; com uma lista fixa e curta ele deixa a cápsula
  vazia de um lado. Só ele recolhe (`.scrolling(isCollapsed:onExpand:)`).
- `.scrollable` alinha a fileira à esquerda, com cada chip na largura do
  texto, e rola livremente na horizontal quando não cabe; trocar a escolha
  traz o chip para dentro da cápsula. Se as opções cabem, a cápsula abraça
  só elas.

## LiquidGlassPicker: tamanho e fundo

| Parâmetro | Valor | Quando |
| --- | --- | --- |
| `size:` | `.regular` (padrão) | Toque: 44 pt de altura, texto de 15 pt |
| `size:` | `.compact` | Ponteiro (Mac): 32 pt de altura, texto de 13 pt |
| `track:` | `.glass` (padrão) | O seletor fica sobre o conteúdo da tela |
| `track:` | `.recessed` | O seletor fica sobre algo que já é vidro (painel, inspector, sheet) |

- Vidro sobre vidro desenha um aro claro em volta do chip, um contorno dentro
  do outro. Sobre vidro, use `track: .recessed`: uma calha discreta, sem aro.
- `selectedColor:` é a cor do texto no chip escolhido (branco por padrão).
  Troque quando o `accent` for claro.
- No modo `.fixed` o chip é um só e se desloca até a opção escolhida. Não
  aplique o seletor a cada ramo de um `switch` dentro de um `Group`: cada ramo
  ganha um seletor próprio e a troca vira um cross-fade em vez do deslize.

## Usar num app

- XcodeGen (`project.yml`): `packages: GabeKit: url:
  https://github.com/gabealves-jpg/GabeKit` com `from: <versão>` e, no
  target, `- package: GabeKit` com `product: <Produto>`.
- Projeto Xcode: File › Add Package Dependencies, colar a URL e escolher a
  regra "Up to Next Major".

Para mexer no pacote vendo o resultado num app, aponte o app para
`path: ../GabeKit` (XcodeGen) ou arraste esta pasta para o projeto no Xcode,
que passa a usar a cópia local. Ao terminar: commit e tag nova aqui
(`git tag 0.2.0 && git push --tags`), e o app volta para `url:` com o
`from` atualizado. Nenhum app faz commit apontando para `path:`.

Componente novo: pasta em `Sources/<Produto>/`, `.library` e `.target` no
`Package.swift`, tipos e inits `public`, e nenhuma dependência de um app
(cores, fontes e modos de desempenho entram como parâmetros).

## Testes

```
xcodebuild -scheme GabeKit -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' test
```
