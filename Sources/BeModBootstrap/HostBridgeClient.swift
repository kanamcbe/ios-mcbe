import Foundation
import BeModBootstrapEntry

/// A value-only copy of metadata supplied by the registered host adapter.
/// No Minecraft-owned pointer crosses into this type.
public struct BeModHostRuntimeInfo: Sendable, Equatable {
    public let abiMajor: UInt16
    public let abiMinor: UInt16
    public let platform: UInt32
    public let architecture: UInt32
    public let capabilities: UInt64
    public let gameBuild: String
}


/// A pointer-free copy of the host's current coarse game phase.
public struct BeModGameRuntimeSnapshot: Sendable, Equatable {
    public let phase: UInt32
    public let monotonicTimeNanoseconds: UInt64
}

/// Errors returned while querying the process-local host adapter.
public enum BeModHostBridgeClientError: Error, Equatable {
    case adapterNotReady
    case unsupported
    case abiMismatch
    case invalidHostResponse
    case bridgeFailure(Int32)
}

/// Runtime-side, read-only entry point for the currently registered host.
public enum BeModHostBridgeClient {
    /// Fetches a validated, copied game-state snapshot from the native bridge.
    public static func gameSnapshot() throws -> BeModGameRuntimeSnapshot {
        var raw = BeModGameSnapshotV1()
        let result = BeModCopyGameSnapshotV1(&raw)

        switch result {
        case Int32(BEMOD_BRIDGE_OK):
            break
        case Int32(BEMOD_BRIDGE_NOT_READY):
            throw BeModHostBridgeClientError.adapterNotReady
        case Int32(BEMOD_BRIDGE_NOT_SUPPORTED):
            throw BeModHostBridgeClientError.unsupported
        case Int32(BEMOD_BRIDGE_ABI_MISMATCH):
            throw BeModHostBridgeClientError.abiMismatch
        case Int32(BEMOD_BRIDGE_INVALID_ARGUMENT):
            throw BeModHostBridgeClientError.invalidHostResponse
        default:
            throw BeModHostBridgeClientError.bridgeFailure(result)
        }

        return BeModGameRuntimeSnapshot(
            phase: raw.phase,
            monotonicTimeNanoseconds: raw.monotonic_time_ns
        )
    }

    /// Fetches a validated, copied metadata snapshot from the native bridge.
    /// This call does not discover or register a Minecraft adapter.
    public static func hostInfo() throws -> BeModHostRuntimeInfo {
        var raw = BeModHostInfoV1()
        let result = BeModCopyHostInfoV1(&raw)

        switch result {
        case Int32(BEMOD_BRIDGE_OK):
            break
        case Int32(BEMOD_BRIDGE_NOT_READY):
            throw BeModHostBridgeClientError.adapterNotReady
        case Int32(BEMOD_BRIDGE_NOT_SUPPORTED):
            throw BeModHostBridgeClientError.unsupported
        case Int32(BEMOD_BRIDGE_ABI_MISMATCH):
            throw BeModHostBridgeClientError.abiMismatch
        case Int32(BEMOD_BRIDGE_INVALID_ARGUMENT):
            throw BeModHostBridgeClientError.invalidHostResponse
        default:
            throw BeModHostBridgeClientError.bridgeFailure(result)
        }

        let build = withUnsafePointer(to: &raw.game_build) { pointer in
            pointer.withMemoryRebound(
                to: CChar.self,
                capacity: Int(BEMOD_HOST_BRIDGE_GAME_BUILD_CAPACITY)
            ) {
                String(cString: $0)
            }
        }

        return BeModHostRuntimeInfo(
            abiMajor: raw.abi_major,
            abiMinor: raw.abi_minor,
            platform: raw.platform,
            architecture: raw.architecture,
            capabilities: raw.capabilities,
            gameBuild: build
        )
    }
}
