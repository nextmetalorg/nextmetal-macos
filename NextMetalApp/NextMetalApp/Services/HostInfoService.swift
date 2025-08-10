import Foundation
import SwiftUI

@MainActor
final class HostInfoService: ObservableObject {
    @Published var snapshot: HostSnapshot = .empty

    func refresh() async {
        snapshot = await HostSnapshot.read()
    }
    
    
}
