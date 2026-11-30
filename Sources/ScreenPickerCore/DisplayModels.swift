import Foundation

public struct DisplayInfo: Equatable, Identifiable, Sendable {
    public let identifier: String
    public let serialID: String?
    public let typeDescription: String
    public let isBuiltIn: Bool
    public let isEnabled: Bool

    public var id: String {
        identifier
    }

    public var displayName: String {
        guard !isBuiltIn, let serialID, !serialID.isEmpty else {
            return typeDescription
        }

        return "\(typeDescription) (\(serialID))"
    }

    public init(
        identifier: String,
        serialID: String?,
        typeDescription: String,
        isBuiltIn: Bool,
        isEnabled: Bool
    ) {
        self.identifier = identifier
        self.serialID = serialID
        self.typeDescription = typeDescription
        self.isBuiltIn = isBuiltIn
        self.isEnabled = isEnabled
    }
}
