// ============================================================
// ContentView.swift — Memory Card Game
// A beginner-friendly SwiftUI app using the MVVM pattern.
//
// Architecture Overview:
//   Model      →  Card  (the data)
//   ViewModel  →  MemoryGameViewModel  (the logic)
//   View       →  ContentView, CardView, WinBannerView  (the UI)
//
// Assignment Features:
//   ✅ Grid of face-down cards
//   ✅ Tap to flip
//   ✅ Matched cards disappear
//   ✅ Non-matching cards flip back after delay
//   ✅ Reset / New Game button
//   ✅ [Stretch] Picker to choose number of pairs
//   ✅ [Stretch] ScrollView for overflow
//   ✅ [Stretch] Colored UI, animations, transitions
// ============================================================

import SwiftUI

// ============================================================
// MARK: - Model
//
// A Card is a simple data container. It conforms to Identifiable
// so SwiftUI's ForEach can uniquely track each card in the grid.
// ============================================================
struct Card: Identifiable {
    let id: Int           // Unique ID for this card instance
    let emoji: String     // The symbol shown on the card's face
    var isFlipped: Bool = false   // True when the card is face-up
    var isMatched: Bool = false   // True when the pair has been found
}


// ============================================================
// MARK: - ViewModel
//
// MemoryGameViewModel holds ALL game logic and mutable state.
//
// Key SwiftUI concepts:
//   • ObservableObject  — lets this class broadcast changes to views
//   • @Published        — marks properties that trigger view re-renders
// ============================================================
class MemoryGameViewModel: ObservableObject {

    // Any view observing this object redraws when these change.
    @Published var cards: [Card] = []
    @Published var isGameWon: Bool = false
    @Published var pairCount: Int = 8  // [Stretch] Selectable number of pairs

    // Full emoji pool — supports up to 12 pairs.
    private let allEmojis = [
        "🐶", "🐱", "🐻", "🦊", "🐸",
        "🦁", "🐯", "🐨", "🦋", "🌸",
        "🍎", "🚀"
    ]

    // Available pair options shown in the Picker.
    let pairOptions = [4, 6, 8]

    // Index of the first card tapped (nil = no card waiting).
    private var firstFlippedIndex: Int? = nil

    // Blocks input while a mismatch delay is in progress.
    private var isProcessing = false

    init() { startNewGame() }

    // MARK: Start / Restart
    // Builds a fresh shuffled deck using the selected pair count.
    func startNewGame() {
        isGameWon         = false
        firstFlippedIndex = nil
        isProcessing      = false

        // Pick only as many emojis as the selected pair count.
        let selectedEmojis = Array(allEmojis.prefix(pairCount))

        // Create two cards per emoji (a pair), then shuffle.
        var deck: [Card] = []
        for (index, emoji) in selectedEmojis.enumerated() {
            deck.append(Card(id: index * 2,     emoji: emoji))  // card A
            deck.append(Card(id: index * 2 + 1, emoji: emoji))  // card B
        }
        cards = deck.shuffled()
    }

    // MARK: Handle a Card Tap
    func cardTapped(_ card: Card) {

        // Bail out if we're animating, card doesn't exist,
        // or the card is already resolved.
        guard
            !isProcessing,
            let index = cards.firstIndex(where: { $0.id == card.id }),
            !cards[index].isMatched,
            !cards[index].isFlipped
        else { return }

        // Step 1 — Flip the tapped card face-up.
        cards[index].isFlipped = true

        if let firstIndex = firstFlippedIndex {

            // ── SECOND CARD TAPPED ──────────────────────────────
            isProcessing = true

            if cards[firstIndex].emoji == cards[index].emoji {
                // ✅ Match! Mark both — they will disappear via animation.
                cards[firstIndex].isMatched = true
                cards[index].isMatched      = true
                firstFlippedIndex           = nil
                isProcessing               = false
                checkForWin()

            } else {
                // ❌ No match. Wait 1 second, then flip back face-down.
                let a = firstIndex
                let b = index
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                    guard let self else { return }
                    self.cards[a].isFlipped = false
                    self.cards[b].isFlipped = false
                    self.firstFlippedIndex  = nil
                    self.isProcessing       = false
                }
            }

        } else {
            // ── FIRST CARD TAPPED ───────────────────────────────
            firstFlippedIndex = index
        }
    }

    // MARK: Win Detection
    private func checkForWin() {
        guard cards.allSatisfy({ $0.isMatched }) else { return }
        // Short delay so the last pair's disappear animation plays first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            self.isGameWon = true
        }
    }
}


// ============================================================
// MARK: - Card View
//
// Renders one card. The card has two faces:
//   • Back  — indigo/purple gradient with "?" (face-down)
//   • Front — white card showing the emoji (face-up)
//
// When matched, the card shrinks and fades away.
// The 3D flip uses rotation3DEffect + opacity to avoid
// showing a mirrored image past 90°.
// ============================================================
struct CardView: View {
    let card: Card

    private var showFront: Bool { card.isFlipped || card.isMatched }

    var body: some View {
        ZStack {

            // ── Front Face ─────────────────────────────────────
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.12), radius: 4, x: 0, y: 2)

                Text(card.emoji)
                    .font(.system(size: 36))
            }
            .opacity(showFront ? 1 : 0)

            // ── Back Face ──────────────────────────────────────
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [.indigo, .purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Image(systemName: "questionmark")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
            }
            .opacity(showFront ? 0 : 1)
        }
        // ── 3D flip animation ─────────────────────────────────
        // Face-down = 180°, Face-up = 0°
        .rotation3DEffect(
            .degrees(showFront ? 0 : 180),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.5
        )
        .animation(.easeInOut(duration: 0.4), value: showFront)
        .frame(height: 90)
        // ── Disappear animation when matched ──────────────────
        // The 0.6s delay lets the flip finish before cards vanish.
        .opacity(card.isMatched ? 0 : 1)
        .scaleEffect(card.isMatched ? 0.5 : 1)
        .animation(
            .easeOut(duration: 0.35).delay(0.6),
            value: card.isMatched
        )
    }
}


// ============================================================
// MARK: - Win Banner View
// ============================================================
struct WinBannerView: View {
    var body: some View {
        VStack(spacing: 4) {
            Text("🎉 You Win! 🎉")
                .font(.title2.bold())
                .foregroundColor(.white)
            Text("All pairs matched!")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.9))
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        colors: [.green, .teal],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        )
        .padding(.horizontal)
    }
}


// ============================================================
// MARK: - Content View (Main Screen)
//
// @StateObject creates and owns the ViewModel exactly once,
// keeping it alive for the lifetime of this view.
// ============================================================
struct ContentView: View {

    @StateObject private var viewModel = MemoryGameViewModel()

    // 4-column grid. Spacing between columns = 10 pt.
    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: 10),
        count: 4
    )

    var body: some View {
        ZStack {

            // ── Background ──────────────────────────────────────
            Color(red: 0.94, green: 0.94, blue: 0.99)
                .ignoresSafeArea()

            VStack(spacing: 16) {

                // ── Title ────────────────────────────────────────
                Text("Memory Game")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundColor(.indigo)
                    .padding(.top, 12)

                // ── [Stretch] Pair Count Picker ──────────────────
                // Lets the user choose how many pairs to play with.
                // Picker binds to viewModel.pairCount directly.
                // .onChange restarts the game whenever the selection changes.
                VStack(spacing: 4) {
                    Text("Number of Pairs")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Picker("Pairs", selection: $viewModel.pairCount) {
                        ForEach(viewModel.pairOptions, id: \.self) { count in
                            Text("\(count) Pairs").tag(count)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                }
                .onChange(of: viewModel.pairCount) { _ in
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                        viewModel.startNewGame()
                    }
                }

                // ── [Stretch] ScrollView ─────────────────────────
                // Wraps the card grid so the user can scroll when
                // many cards are displayed (e.g., 8 pairs = 16 cards).
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(viewModel.cards) { card in
                            CardView(card: card)
                                .onTapGesture {
                                    viewModel.cardTapped(card)
                                }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                }

                // ── Win Banner ───────────────────────────────────
                if viewModel.isGameWon {
                    WinBannerView()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                // ── New Game Button ──────────────────────────────
                Button {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
                        viewModel.startNewGame()
                    }
                } label: {
                    Label("New Game", systemImage: "arrow.clockwise")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.indigo)
                        )
                        .padding(.horizontal)
                }
                .padding(.bottom, 20)
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: viewModel.isGameWon)
    }
}


// ============================================================
// MARK: - Preview
// ============================================================
#Preview {
    ContentView()
}
