import SwiftUI

struct WheelPicker<Data, Content>: View where Data: RandomAccessCollection, Data.Element: Equatable, Data.Index == Int, Content: View {
    let items: Data
    let visibleItemsCount: Int
    let itemHeight: CGFloat
    let onScroll: (CGFloat) -> Void
    let onSelectionChanged: (Int) -> Void
    let itemContent: (Data.Element, Bool) -> Content
    
    // Multiplier to create the illusion of infinity
    private let multiplier = 1000
    
    @State private var centeredIndex: Int = 0
    
    // Haptics
    private let hapticGenerator = UISelectionFeedbackGenerator()
    
    init(
        items: Data,
        initialIndex: Int = 0,
        visibleItemsCount: Int = 5,
        itemHeight: CGFloat = 60,
        onScroll: @escaping (CGFloat) -> Void,
        onSelectionChanged: @escaping (Int) -> Void,
        @ViewBuilder itemContent: @escaping (Data.Element, Bool) -> Content
    ) {
        self.items = items
        self.onScroll = onScroll
        self.visibleItemsCount = visibleItemsCount
        self.itemHeight = itemHeight
        self.onSelectionChanged = onSelectionChanged
        self.itemContent = itemContent
        
        // Initialize state logic for "center"
        _centeredIndex = State(initialValue: (items.count * multiplier / 2) + initialIndex)
    }
    
    var body: some View {
        GeometryReader { geometry in
            let viewportHeight = geometry.size.height
            let centerY = viewportHeight / 2
            
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    ForEach(0..<(items.count * multiplier), id: \.self) { globalIndex in
                        let itemIndex = globalIndex % items.count
                        let item = items[itemIndex]
                        
                        GeometryReader { itemGeo in
                            let itemMidY = itemGeo.frame(in: .named("ScrollContainer")).midY
                            let distanceFromCenter = abs(centerY - itemMidY)
                            
                            // Visual Transform Logic based on Kotlin implementation
                            // Center (distance 0) -> Scale 1.2, Alpha 1.0
                            // Edge -> Scale 0.7, Alpha 0.3
                            
                            let maxDist = (CGFloat(visibleItemsCount) * itemHeight) / 2.0
                            let distFraction = min(distanceFromCenter / maxDist, 1.0)
                            
                            let scale = 1.2 - (0.5 * distFraction) // Lerp(1.2, 0.7)
                            let alpha = 1.0 - (0.7 * distFraction) // Lerp(1.0, 0.3)
                            
                            // 3D Rotation
                            // Rotation limit 25 degrees
                            let rotationLimit: Double = 25
                            let rotationDegrees = Double(distFraction) * rotationLimit * (itemMidY < centerY ? 1 : -1)

                            itemContent(item, globalIndex == centeredIndex)
                                .frame(width: itemGeo.size.width) // Force width to match container to ensure centering
                                .scaleEffect(scale)
                                .opacity(alpha)
                                .rotation3DEffect(
                                    .degrees(rotationDegrees),
                                    axis: (x: 1, y: 0, z: 0),
                                    perspective: 0.5
                                )

                        }
                        .frame(height: itemHeight)
                    }
                }
                .scrollTargetLayout()
                .onGeometryChange(for: CGFloat.self) { stack in
                    let top = stack.frame(in: .named("ScrollContainer")).minY
                    let position = (centerY - top) / itemHeight - 0.5
                    return min(max(0, position), CGFloat(items.count * multiplier - 1))
                } action: { position in
                    onScroll(position.truncatingRemainder(dividingBy: CGFloat(items.count)))
                }
            }
            .coordinateSpace(name: "ScrollContainer")
            .scrollTargetBehavior(.viewAligned) // iOS 17 Snap
            .scrollPosition(id: scrollPositionBinding, anchor: .center)
            .frame(height: itemHeight * CGFloat(visibleItemsCount))
            .onAppear {
                // Prepare haptics
                hapticGenerator.prepare()
                
                // Initial Scroll Step
                // We need to set the initial scroll position.
                // Using scrollPosition(id:) with an Int binding corresponding to the ForEach ID data values.
                // Since ForEach uses Int range, we can bind to Int.
            }
            .onChange(of: centeredIndex) { newVal in
                let realIndex = newVal % items.count
                onSelectionChanged(realIndex)
                hapticGenerator.selectionChanged()
                
                // Reset logic for infinite loop illusion
                // If we get too far from true center, jump back.
                // Center of whole list is (count * multiplier / 2)
                // We do this check silently if possible, but SwiftUI scroll jump might be visible.
                // Given multiplier=1000, it's unlikely a user scrolls 500 sets.
                // We can skip the complex reset logic for now unless requested strictly.
                // The Kotlin one does it, but doing it in SwiftUI smoothly without jank is hard.
                // 1000 copies is usually enough for "infinite" feel.
            }
        }
    }
    
    // Binding helper for scrollPosition
    // scrollPosition takes a Binding<ID?>. Our IDs are Ints.
    private var scrollPositionBinding: Binding<Int?> {
        Binding<Int?>(
            get: { centeredIndex },
            set: { val in
                if let val = val {
                    centeredIndex = val
                }
            }
        )
    }
}
