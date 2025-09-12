import SwiftUI

// MARK: - Model
struct Player: Identifiable {
    let id = UUID()
    var name: String
    var tokenAsset: String
    var position: Int = 0
}

// MARK: - ViewModel
final class GameViewModel: ObservableObject {
    @Published var players: [Player] = []
    @Published var currentPlayerIndex: Int = 0
    @Published var diceValue: Int = 1
    @Published var isRolling: Bool = false

    @Published var winnerIndex: Int? = nil
    @Published var showWinnerAlert: Bool = false

    let snakes: [Int: Int] = [
           99: 41, 95: 77, 89: 53,
           66: 45, 54: 31, 43: 18,
           40: 3, 27:5
       ]
       let ladders: [Int: Int] = [
           4: 25, 13: 46, 33: 49,
           42: 63, 50: 69, 62: 81,
           74: 92
       ]

    func setupPlayers(count: Int) {
        let tokenAssets = ["red", "blue", "green", "yellow"]
        players = (0..<count).map { i in
            Player(name: "Player \(i + 1)", tokenAsset: tokenAssets[i], position: 0)
        }
        currentPlayerIndex = 0
        diceValue = 1
        isRolling = false
        winnerIndex = nil
        showWinnerAlert = false
    }

    func rollDice() {
        guard !isRolling, winnerIndex == nil, players.count > 0 else { return }
        isRolling = true
        var ticks = 0
        let timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { t in
            ticks += 1
            self.diceValue = Int.random(in: 1...6)
            if ticks >= 12 {
                t.invalidate()
                self.isRolling = false
                self.finishRoll()
            }
        }
        RunLoop.current.add(timer, forMode: .common)
    }

    private func finishRoll() {
        let steps = diceValue
        moveStepByStep(steps: steps)
    }

    private func moveStepByStep(steps: Int) {
        guard steps > 0 else {
            applySnakeOrLadderIfAny()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            var p = self.players[self.currentPlayerIndex]
            let nextPos = min(p.position + 1, 100)
            p.position = nextPos
            withAnimation(.easeInOut(duration: 0.22)) {
                self.players[self.currentPlayerIndex] = p
            }
            if nextPos == 100 {
                self.winnerIndex = self.currentPlayerIndex
                self.showWinnerAlert = true
                return
            }
            self.moveStepByStep(steps: steps - 1)
        }
    }

    private func applySnakeOrLadderIfAny() {
        let pos = players[currentPlayerIndex].position

        if let tail = snakes[pos] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                var p = self.players[self.currentPlayerIndex]
                p.position = tail
                self.players[self.currentPlayerIndex] = p
                self.finishTurnOrWinCheck()
            }
            return
        }

        if let top = ladders[pos] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                var p = self.players[self.currentPlayerIndex]
                p.position = top
                self.players[self.currentPlayerIndex] = p
                self.finishTurnOrWinCheck()
            }
            return
        }

        finishTurnOrWinCheck()
    }

    private func finishTurnOrWinCheck() {
        let p = players[currentPlayerIndex]
        if p.position == 100 {
            winnerIndex = currentPlayerIndex
            showWinnerAlert = true
        } else {
            currentPlayerIndex = (currentPlayerIndex + 1) % players.count
        }
    }

    func resetGame() {
        for i in players.indices { players[i].position = 0 }
        currentPlayerIndex = 0
        diceValue = 1
        isRolling = false
        winnerIndex = nil
        showWinnerAlert = false
    }
}

// MARK: - View
struct ContentView: View {
    @StateObject private var vm = GameViewModel()
    @State private var selectedPlayerCount: Int? = nil

    var body: some View {
        Group {
            if selectedPlayerCount == nil {
                setupView
            } else {
                gameView
                    .alert(isPresented: $vm.showWinnerAlert) {
                        let winnerText = vm.winnerIndex.map { "Player \($0 + 1)" } ?? "Player"
                        return Alert(
                            title: Text("🏆 Winner!"),
                            message: Text("\(winnerText) reached 100 and wins!"),
                            dismissButton: .default(Text("New Game")) {
                                vm.resetGame()
                                selectedPlayerCount = nil
                            }
                        )
                    }
            }
        }
    }

    // Setup screen
    var setupView: some View {
        VStack(spacing: 20) {
            Text("Snake & Ladder")
                .font(.largeTitle)
                .bold()

            Text("Select players")
                .font(.headline)

            HStack(spacing: 14) {
                ForEach(2...4, id: \.self) { n in
                    Button(action: {
                        selectedPlayerCount = n
                        vm.setupPlayers(count: n)
                    }) {
                        Text("\(n)")
                            .font(.title2)
                            .frame(width: 72, height: 72)
                            .background(Color.blue.opacity(0.85))
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
            }

            Spacer()
        }
        .padding()
    }

    // Game screen
    var gameView: some View {
        VStack {
            GeometryReader { geo in
                let boardSize = min(geo.size.width, geo.size.height * 0.78)
                let boardOriginX = (geo.size.width - boardSize) / 2
                let boardOriginY = (geo.size.height - boardSize) / 2

                ZStack {
                    Image("board")
                        .resizable()
                        .frame(width: boardSize, height: boardSize)
                        .position(x: boardOriginX + boardSize/2, y: boardOriginY + boardSize/2)

                    ForEach(vm.players) { player in
                        let pos = tokenPoint(for: player.position, boardSize: boardSize, origin: CGPoint(x: boardOriginX, y: boardOriginY))
                        Image(player.tokenAsset)
                            .resizable()
                            .frame(width: boardSize / 12, height: boardSize / 12)
                            .position(x: pos.x, y: pos.y)
                            .animation(.easeInOut(duration: 0.18), value: player.position)
                    }
                }
            }
            .frame(maxHeight: 520)
            .padding()

            Spacer()

            VStack(spacing: 12) {
                Image("dice\(vm.diceValue)")
                    .resizable()
                    .frame(width: 96, height: 96)
                    .rotationEffect(vm.isRolling ? .degrees(360) : .degrees(0))
                    .animation(vm.isRolling ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default, value: vm.isRolling)

                Button(action: vm.rollDice) {
                    Text(vm.players.isEmpty ? "No players" : "\(vm.players[vm.currentPlayerIndex].name) - Roll Dice")
                        .font(.headline)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(vm.isRolling ? Color.gray : Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                        .padding(.horizontal)
                }
                .disabled(vm.isRolling)

                // Replace Menu with visible buttons
                HStack(spacing: 12) {
                    ForEach(2...4, id: \.self) { n in
                        Button(action: {
                            selectedPlayerCount = n
                            vm.setupPlayers(count: n)
                        }) {
                            Text("\(n) Players")
                                .font(.subheadline)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 14)
                                .background(Color.orange.opacity(0.8))
                                .foregroundColor(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
                .padding(.top, 6)

                HStack {
                    Button("Reset Game") {
                        vm.resetGame()
                    }
                    .foregroundColor(.blue)

                    Spacer()

                    Text("Turn: \(vm.players.isEmpty ? "-" : vm.players[vm.currentPlayerIndex].name)")
                        .font(.subheadline)
                        .padding(.trailing)
                }
                .padding(.horizontal)

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(vm.players.enumerated()), id: \.element.id) { idx, player in
                        HStack {
                            Image(player.tokenAsset)
                                .resizable()
                                .frame(width: 18, height: 18)
                            Text("\(player.name) — Square \(player.position)")
                                .fontWeight(vm.currentPlayerIndex == idx ? .bold : .regular)
                        }
                    }
                }
                .padding()
            }
            .padding(.bottom)
        }
    }

    // Helpers
    func tokenPoint(for square: Int, boardSize: CGFloat, origin: CGPoint) -> CGPoint {
        if square <= 0 {
            let startX = origin.x + boardSize * 0.08
            let startY = origin.y + boardSize + boardSize * 0.08
            return CGPoint(x: startX, y: startY)
        }

        let cell = boardSize / 10.0
        let row = (square - 1) / 10
        let indexInRow = (square - 1) % 10
        let col = (row % 2 == 0) ? indexInRow : (9 - indexInRow)
        let invertedRow = 9 - row

        let x = origin.x + CGFloat(col) * cell + cell / 2
        let y = origin.y + CGFloat(invertedRow) * cell + cell / 2
        return CGPoint(x: x, y: y)
    }
}

// MARK: - Preview
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}


