import SwiftUI
#if canImport(UIKit)
import UIKit
private typealias PlatformFont = UIFont
#elseif canImport(AppKit)
import AppKit
private typealias PlatformFont = NSFont
#endif

/// Seletor numa cápsula de Liquid Glass, com a opção escolhida num chip do
/// accent. Tem dois modos, e o modo é obrigatório porque cada um só serve
/// para um tipo de lista:
///
/// - `.fixed`: poucas opções, todas sempre visíveis, dividindo a cápsula em
///   partes iguais; o chip desliza até a opção tocada. Para conjuntos
///   fechados e curtos (2–4 itens que cabem na largura): "Semana / Mês /
///   Ano", "Entradas / Saídas".
/// - `.scrolling`: a escolhida fica sempre no centro e as vizinhas saem
///   pelas bordas; tocar numa vizinha faz a fileira deslizar. Para
///   sequências contínuas em que só a vizinhança importa e as opções mudam
///   com a escolha: meses, semanas, anos. Passe só a janela em volta da
///   escolhida (ex.: mês anterior, atual e seguinte). Com uma lista fixa e
///   curta, este modo deixa a cápsula vazia de um lado — use `.fixed`.
/// - `.scrollable`: barra de rolagem livre, alinhada à esquerda, com cada
///   chip na largura do próprio texto. Para listas abertas, de tamanho
///   variável ou definidas pelo usuário (filtros, categorias): a fileira rola
///   na horizontal quando não cabe e traz a escolhida para dentro da
///   cápsula; quando cabe, a cápsula abraça as opções a partir da esquerda.
///
/// Nasceu no seletor de meses da Início do Cashola (`HomeMonthHeader`).
public struct LiquidGlassPicker<Value: Hashable>: View {
    public struct Option {
        public let value: Value
        public let label: String

        public init(value: Value, label: String) {
            self.value = value
            self.label = label
        }
    }

    public enum Mode {
        /// Todas as opções visíveis, em partes iguais.
        case fixed
        /// Escolhida no centro, vizinhas saindo pelas bordas. Recolhido
        /// (`isCollapsed`), a cápsula encolhe até o chip escolhido e qualquer
        /// toque chama `onExpand`.
        case scrolling(isCollapsed: Bool = false, onExpand: (() -> Void)? = nil)
        /// Fileira alinhada à esquerda que rola livremente na horizontal.
        case scrollable
    }

    public enum Size: Sendable {
        /// 44 pt de altura, texto de 15 pt: para o toque (iPhone, iPad).
        case regular
        /// 32 pt de altura, texto de 13 pt: para o ponteiro (Mac).
        case compact
    }

    public enum Track: Sendable {
        /// Cápsula de Liquid Glass: o seletor sobre o conteúdo da tela.
        case glass
        /// Calha discreta, sem vidro: o seletor sobre uma superfície que já
        /// é vidro (painel, inspector, sheet). Vidro sobre vidro desenha um
        /// aro claro em volta do chip, um contorno dentro do outro.
        case recessed
    }

    private let title: String
    @Binding private var selection: Value
    private let options: [Option]
    private let mode: Mode
    private let size: Size
    private let track: Track
    private let accent: Color
    private let selectedColor: Color
    private let unselectedColor: Color
    private let prefersReducedVisualEffects: Bool
    private let prefersReducedMotion: Bool?
    private let hapticFeedback: Bool
    private let onSelectedTap: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var selectionAnimation
    /// Largura natural da fileira no modo `.scrollable`, para a cápsula
    /// abraçar as opções quando elas cabem.
    @State private var scrollableContentWidth: CGFloat?

    private var metrics: LiquidGlassPickerMetrics {
        switch size {
        case .regular: .regular
        case .compact: .compact
        }
    }

    private static var animation: Animation { .spring(response: 0.34, dampingFraction: 0.84) }

    /// - Parameters:
    ///   - title: rótulo de acessibilidade do controle.
    ///   - mode: `.fixed` para listas curtas e fechadas; `.scrolling` para
    ///     sequências contínuas (veja a documentação do tipo).
    ///   - size: `.regular` para o toque, `.compact` para o ponteiro.
    ///   - track: `.glass` sobre o conteúdo da tela; `.recessed` quando o
    ///     seletor já está sobre vidro.
    ///   - accent: cor do chip escolhido.
    ///   - selectedColor: cor do texto no chip escolhido (branco por
    ///     padrão; mude quando o accent for claro).
    ///   - unselectedColor: cor do texto das outras opções.
    ///   - prefersReducedVisualEffects: troca o vidro por um fundo sólido.
    ///   - prefersReducedMotion: `nil` segue o ajuste de acessibilidade.
    ///   - hapticFeedback: haptic de seleção a cada troca.
    ///   - onSelectedTap: toque na opção já escolhida (ex.: voltar ao mês atual).
    public init(
        _ title: String,
        selection: Binding<Value>,
        options: [Option],
        mode: Mode,
        size: Size = .regular,
        track: Track = .glass,
        accent: Color = .accentColor,
        selectedColor: Color = .white,
        unselectedColor: Color = .secondary,
        prefersReducedVisualEffects: Bool = false,
        prefersReducedMotion: Bool? = nil,
        hapticFeedback: Bool = true,
        onSelectedTap: (() -> Void)? = nil
    ) {
        self.title = title
        _selection = selection
        self.options = options
        self.mode = mode
        self.size = size
        self.track = track
        self.accent = accent
        self.selectedColor = selectedColor
        self.unselectedColor = unselectedColor
        self.prefersReducedVisualEffects = prefersReducedVisualEffects
        self.prefersReducedMotion = prefersReducedMotion
        self.hapticFeedback = hapticFeedback
        self.onSelectedTap = onSelectedTap
    }

    private var reducesMotion: Bool {
        prefersReducedMotion ?? accessibilityReduceMotion
    }

    private var selectedIndex: Int {
        options.firstIndex { $0.value == selection } ?? 0
    }

    private var isCollapsed: Bool {
        if case .scrolling(let isCollapsed, _) = mode { return isCollapsed }
        return false
    }

    public var body: some View {
        Group {
            switch mode {
            case .fixed:
                fixedBody
            case .scrolling:
                scrollingBody
            case .scrollable:
                scrollableBody
            }
        }
        .frame(height: metrics.controlHeight)
        .sensoryFeedback(.selection, trigger: selection) { _, _ in hapticFeedback }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    // MARK: - Fixed

    private var fixedBody: some View {
        let selectedIndex = selectedIndex
        let metrics = metrics
        return HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                chip(options[index], isSelected: index == selectedIndex, fillsWidth: true, drawsSelection: false)
            }
        }
        // Um chip só, que se desloca. Um chip criado na opção escolhida e
        // desfeito na anterior (matchedGeometryEffect) ficava nas duas por
        // um instante e atravessava o trajeto meio apagado.
        .background {
            GeometryReader { proxy in
                let width = proxy.size.width / CGFloat(max(options.count, 1))
                Capsule(style: .continuous)
                    .fill(accent)
                    .frame(width: width, height: metrics.chipHeight)
                    .offset(x: CGFloat(selectedIndex) * width)
                    .animation(reducesMotion ? nil : Self.animation, value: selectedIndex)
            }
        }
        .padding(.horizontal, metrics.inset)
        .frame(maxWidth: .infinity)
        .frame(height: metrics.controlHeight)
        .background { background }
    }

    // MARK: - Scrolling

    private var scrollingBody: some View {
        let selectedIndex = selectedIndex
        let widths = options.indices.map { index in
            let textWidth = (options[index].label as NSString).size(withAttributes: [.font: metrics.platformFont]).width
            return ceil(textWidth) + 2 * (index == selectedIndex ? metrics.selectedChipPadding : metrics.chipPadding)
        }
        let offsets = LiquidGlassPickerLayout.centeredOffsets(
            widths: widths,
            selectedIndex: selectedIndex,
            spacing: metrics.chipSpacing
        )

        return GeometryReader { proxy in
            let expandedWidth = proxy.size.width
            let selectedWidth = widths.indices.contains(selectedIndex) ? widths[selectedIndex] : expandedWidth
            let targetWidth = isCollapsed
                ? min(expandedWidth, selectedWidth + 2 * metrics.inset)
                : expandedWidth

            ZStack {
                background

                ZStack {
                    ForEach(options.indices, id: \.self) { index in
                        chip(options[index], isSelected: index == selectedIndex, fillsWidth: false)
                            .offset(x: offsets[index])
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, metrics.inset)
                .clipShape(Capsule(style: .continuous))
            }
            .frame(width: targetWidth, height: metrics.controlHeight)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Capsule(style: .continuous))
            .animation(reducesMotion ? nil : Self.animation, value: isCollapsed)
        }
    }

    // MARK: - Scrollable

    private var scrollableBody: some View {
        let selectedIndex = selectedIndex
        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: metrics.chipSpacing) {
                    ForEach(options.indices, id: \.self) { index in
                        chip(options[index], isSelected: index == selectedIndex, fillsWidth: false)
                            .id(index)
                    }
                }
                .padding(.horizontal, metrics.inset)
                .frame(height: metrics.controlHeight)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                    scrollableContentWidth = width
                }
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .clipShape(Capsule(style: .continuous))
            .background { background }
            .frame(maxWidth: scrollableContentWidth ?? .infinity, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onAppear {
                proxy.scrollTo(selectedIndex, anchor: .center)
            }
            .onChange(of: selectedIndex) { _, newIndex in
                withAnimation(reducesMotion ? nil : Self.animation) {
                    proxy.scrollTo(newIndex, anchor: .center)
                }
            }
        }
    }

    // MARK: - Peças

    @ViewBuilder
    private var background: some View {
        if prefersReducedVisualEffects {
            Capsule(style: .continuous)
                .fill(Self.solidBackground)
                .overlay {
                    Capsule(style: .continuous)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                }
        } else {
            switch track {
            case .glass:
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .glassEffect(.regular, in: Capsule(style: .continuous))
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.22 : 0.10), radius: 8, y: 3)
            case .recessed:
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(0.1))
            }
        }
    }

    private static var solidBackground: Color {
        #if canImport(UIKit)
        Color(uiColor: .secondarySystemBackground)
        #else
        Color(nsColor: .controlBackgroundColor)
        #endif
    }

    private func chipHorizontalPadding(isSelected: Bool, fillsWidth: Bool) -> CGFloat {
        if fillsWidth { return metrics.fillingChipPadding }
        // Na fileira livre a largura não muda com a escolha: senão os chips
        // vizinhos pulam a cada toque.
        if case .scrollable = mode { return metrics.scrollableChipPadding }
        return isSelected ? metrics.selectedChipPadding : metrics.chipPadding
    }

    /// - Parameter drawsSelection: `false` quando quem desenha o chip
    ///   escolhido é a fileira (modo `.fixed`).
    private func chip(
        _ option: Option,
        isSelected: Bool,
        fillsWidth: Bool,
        drawsSelection: Bool = true
    ) -> some View {
        let isHidden = isCollapsed && !isSelected
        return Button {
            if case .scrolling(true, let onExpand) = mode {
                onExpand?()
            } else if isSelected {
                onSelectedTap?()
            } else {
                withAnimation(reducesMotion ? nil : Self.animation) {
                    selection = option.value
                }
            }
        } label: {
            Text(option.label)
                .font(metrics.font)
                .foregroundStyle(isSelected ? selectedColor : unselectedColor)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .allowsTightening(true)
                .padding(.horizontal, chipHorizontalPadding(isSelected: isSelected, fillsWidth: fillsWidth))
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .frame(height: metrics.chipHeight)
                .background {
                    if isSelected, drawsSelection {
                        Capsule(style: .continuous)
                            .fill(accent)
                            .matchedGeometryEffect(id: "selected", in: selectionAnimation)
                    }
                }
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .opacity(isHidden ? 0 : 1)
        .scaleEffect(isHidden ? 0.92 : 1)
        .allowsHitTesting(!isHidden)
        .accessibilityHidden(isHidden)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// As medidas de cada tamanho. O `.compact` guarda as proporções do
/// `.regular` na escala do ponteiro.
private struct LiquidGlassPickerMetrics {
    let controlHeight: CGFloat
    let chipHeight: CGFloat
    let inset: CGFloat
    let chipSpacing: CGFloat
    let chipPadding: CGFloat
    let selectedChipPadding: CGFloat
    let scrollableChipPadding: CGFloat
    let fillingChipPadding: CGFloat
    let fontSize: CGFloat

    /// A mesma fonte nos dois mundos: a do SwiftUI desenha, a da
    /// plataforma mede a largura dos chips.
    var font: Font { .system(size: fontSize, weight: .semibold) }
    var platformFont: PlatformFont { .systemFont(ofSize: fontSize, weight: .semibold) }

    static let regular = LiquidGlassPickerMetrics(
        controlHeight: 44, chipHeight: 36, inset: 4, chipSpacing: 4, chipPadding: 14,
        selectedChipPadding: 28, scrollableChipPadding: 16, fillingChipPadding: 8, fontSize: 15
    )
    static let compact = LiquidGlassPickerMetrics(
        controlHeight: 32, chipHeight: 26, inset: 3, chipSpacing: 3, chipPadding: 10,
        selectedChipPadding: 20, scrollableChipPadding: 12, fillingChipPadding: 8, fontSize: 13
    )
}

public enum LiquidGlassPickerLayout {
    /// Deslocamento horizontal de cada chip a partir do centro (modo
    /// `.scrolling`): o escolhido em 0 e os outros encostados nele,
    /// separados por `spacing`.
    public static func centeredOffsets(widths: [CGFloat], selectedIndex: Int, spacing: CGFloat) -> [CGFloat] {
        guard widths.indices.contains(selectedIndex) else {
            return Array(repeating: 0, count: widths.count)
        }
        return widths.indices.map { index in
            if index < selectedIndex {
                return (index..<selectedIndex).reduce(CGFloat.zero) { offset, current in
                    offset - widths[current] / 2 - spacing - widths[current + 1] / 2
                }
            }
            return (selectedIndex..<index).reduce(CGFloat.zero) { offset, current in
                offset + widths[current] / 2 + spacing + widths[current + 1] / 2
            }
        }
    }
}
